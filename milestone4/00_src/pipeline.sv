// ============================================================================
// pipeline: 5-stage RV32I processor  IF | ID | EX | MEM | WB
//
// Configuration (macro M4_CONFIG, default 5):
//   1 stall only          2 stall + forwarding      3 + static taken (BTB)
//   4 + bimodal (BTB+BHT) 5 + G-share (BTB+PHT+GHR)
// Select it at compile time, e.g.  make sim TEST=MCU_TEST XRUN="xrun +define+M4_CONFIG=2"
//
// Memories are synchronous: IMEM is addressed with next_pc, the data bus is
// accessed in MEM and its read data arrives in WB.
// Every pipeline register carries a valid bit; valid = 0 is a bubble.
// Priority of the next PC: misprediction (EX) > stall (ID) > prediction > PC+4.
// ============================================================================
`ifndef M4_CONFIG
    `define M4_CONFIG 5
`endif

module pipeline #(
    parameter int BTB_BITS = 6,     // 64 BTB entries
    parameter int BHT_BITS = 8      // 256 BHT/PHT counters, 8 history bits
) (
    input  logic        i_clk        ,
    input  logic        i_rstn       ,
    // instruction memory
    output logic [31:0] o_imem_addr  ,
    output logic        o_imem_rden  ,
    input  logic [31:0] i_imem_rdata ,
    // system bus (MEM stage request, WB stage response)
    output logic [31:0] o_bus_addr   ,
    output logic [31:0] o_bus_wdata  ,
    output logic [ 3:0] o_bus_bmsk   ,
    output logic        o_bus_wren   ,
    output logic        o_bus_rden   ,
    input  logic [31:0] i_bus_rdata  ,
    // debug (instruction in WB)
    output logic        o_db_valid   ,
    output logic        o_db_branch  ,
    output logic        o_db_mispred
);

    localparam int CFG    = `M4_CONFIG;
    localparam bit FWD_EN = (CFG != 1);
    localparam bit BTB_EN = (CFG == 3) | (CFG == 4) | (CFG == 5);
    localparam bit BHT_EN = (CFG == 4) | (CFG == 5);
    localparam bit GSH_EN = (CFG == 5);

    // PC register starts one word before 0x8000_0000, so the first next_pc
    // (PC + 4) fetches the first instruction.
    localparam logic [31:0] PC_BEFORE_RESET = 32'h7FFF_FFFC;

    localparam logic [1:0] WB_LSU = 2'b00;
    localparam logic [1:0] WB_ALU = 2'b01;
    localparam logic [1:0] WB_PC4 = 2'b10;
    localparam logic [1:0] WB_IMM = 2'b11;

    // =================================================================== IF
    logic [31:0] pc_q, pc4_f, next_pc, pred_pc_f;
    logic        if_valid_q, fetch_en;
    logic        stall_d, flush_e;
    logic [31:0] redirect_pc_e;
    logic        prd_hit_f, prd_taken_f;
    logic [31:0] prd_tgt_f;
    logic [1:0]  prd_cnt_f;
    logic [BHT_BITS-1:0] prd_idx_f;
    logic        unused_c_pc4;

    add_sub u_pc4 (.x(pc_q), .y(32'd4), .c_in(1'b0), .s(pc4_f), .c_out(unused_c_pc4));

    assign pred_pc_f = prd_taken_f ? prd_tgt_f : pc4_f;
    assign next_pc   = flush_e ? redirect_pc_e : (stall_d ? pc_q : pred_pc_f);
    assign fetch_en  = flush_e | ~stall_d;           // hold IMEM output during a stall

    assign o_imem_addr = next_pc;
    assign o_imem_rden = fetch_en;

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            pc_q       <= PC_BEFORE_RESET;
            if_valid_q <= 1'b0;
        end else begin
            if (fetch_en) pc_q <= next_pc;
            if_valid_q <= 1'b1;                      // IMEM output valid from now on
        end
    end

    // ================================================================ IF/ID
    logic        valid_d;
    logic [31:0] pc_d, pc4_d, instr_d, prd_pc_d;
    logic [1:0]  prd_cnt_d;
    logic [BHT_BITS-1:0] prd_idx_d;

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            valid_d   <= 1'b0;
            pc_d      <= '0;
            pc4_d     <= '0;
            instr_d   <= '0;
            prd_pc_d  <= '0;
            prd_cnt_d <= '0;
            prd_idx_d <= '0;
        end else if (flush_e) begin
            valid_d   <= 1'b0;                       // wrong-path instruction
        end else if (!stall_d) begin
            valid_d   <= if_valid_q;
            pc_d      <= pc_q;
            pc4_d     <= pc4_f;
            instr_d   <= i_imem_rdata;
            prd_pc_d  <= pred_pc_f;
            prd_cnt_d <= prd_cnt_f;
            prd_idx_d <= prd_idx_f;
        end
    end

    // =================================================================== ID
    logic [3:0]  alu_op_d, bru_op_d;
    logic        alu_a_sel_d, alu_b_sel_d, reg_wen_d, mem_wr_d, mem_rd_d;
    logic        use_rs1_d, use_rs2_d, insn_vld_d;
    logic [2:0]  imm_sel_d, lsu_type_d;
    logic [1:0]  wb_sel_d;
    logic [4:0]  rs1_d, rs2_d, rd_d;
    logic [31:0] rf_rs1, rf_rs2, rs1_val_d, rs2_val_d, imm_d;
    logic        byp_rs1, byp_rs2;
    logic [31:0] wb_data;
    logic        valid_w, reg_wen_w;
    logic [4:0]  rd_w;

    assign rs1_d = instr_d[19:15];
    assign rs2_d = instr_d[24:20];
    assign rd_d  = instr_d[11:7];

    decoder u_decoder (
        .i_inst     (instr_d    ),
        .o_alu_op   (alu_op_d   ),
        .o_alu_a_sel(alu_a_sel_d),
        .o_alu_b_sel(alu_b_sel_d),
        .o_imm_sel  (imm_sel_d  ),
        .o_wb_sel   (wb_sel_d   ),
        .o_reg_wen  (reg_wen_d  ),
        .o_mem_wr   (mem_wr_d   ),
        .o_mem_rd   (mem_rd_d   ),
        .o_lsu_type (lsu_type_d ),
        .o_bru_op   (bru_op_d   ),
        .o_use_rs1  (use_rs1_d  ),
        .o_use_rs2  (use_rs2_d  ),
        .o_insn_vld (insn_vld_d )
    );

    regfile u_regfile (
        .i_clk     (i_clk              ),
        .i_rstn    (i_rstn             ),
        .i_rs1_addr(rs1_d              ),
        .i_rs2_addr(rs2_d              ),
        .i_rd_addr (rd_w               ),
        .i_rd_data (wb_data            ),
        .i_rd_wren (valid_w & reg_wen_w),
        .o_rs1_data(rf_rs1             ),
        .o_rs2_data(rf_rs2             )
    );

    imm_gen u_imm_gen (
        .i_instr  (instr_d  ),
        .i_imm_sel(imm_sel_d),
        .o_imm    (imm_d    )
    );

    // WB -> ID bypass: the register written this cycle is read in the same cycle
    assign byp_rs1   = FWD_EN & valid_w & reg_wen_w & (rd_w != 5'd0) & (rd_w == rs1_d);
    assign byp_rs2   = FWD_EN & valid_w & reg_wen_w & (rd_w != 5'd0) & (rd_w == rs2_d);
    assign rs1_val_d = byp_rs1 ? wb_data : rf_rs1;
    assign rs2_val_d = byp_rs2 ? wb_data : rf_rs2;

    // ================================================================ ID/EX
    logic        valid_e;
    logic [31:0] pc_e, pc4_e, rs1_val_e, rs2_val_e, imm_e, prd_pc_e;
    logic [4:0]  rs1_e, rs2_e, rd_e;
    logic [3:0]  alu_op_e, bru_op_e;
    logic        alu_a_sel_e, alu_b_sel_e, reg_wen_e, mem_wr_e, mem_rd_e;
    logic [2:0]  lsu_type_e;
    logic [1:0]  wb_sel_e, prd_cnt_e;
    logic [BHT_BITS-1:0] prd_idx_e;

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            valid_e     <= 1'b0;
            pc_e        <= '0;  pc4_e     <= '0;  imm_e     <= '0;
            rs1_val_e   <= '0;  rs2_val_e <= '0;  prd_pc_e  <= '0;
            rs1_e       <= '0;  rs2_e     <= '0;  rd_e      <= '0;
            alu_op_e    <= '0;  bru_op_e  <= '0;  lsu_type_e<= '0;
            alu_a_sel_e <= 1'b0; alu_b_sel_e <= 1'b0;
            reg_wen_e   <= 1'b0; mem_wr_e <= 1'b0; mem_rd_e <= 1'b0;
            wb_sel_e    <= '0;  prd_cnt_e <= '0;  prd_idx_e <= '0;
        end else if (flush_e | stall_d) begin
            valid_e     <= 1'b0;                     // bubble
        end else begin
            valid_e     <= valid_d & insn_vld_d;
            pc_e        <= pc_d;
            pc4_e       <= pc4_d;
            imm_e       <= imm_d;
            rs1_val_e   <= rs1_val_d;
            rs2_val_e   <= rs2_val_d;
            prd_pc_e    <= prd_pc_d;
            rs1_e       <= rs1_d;
            rs2_e       <= rs2_d;
            rd_e        <= rd_d;
            alu_op_e    <= alu_op_d;
            bru_op_e    <= bru_op_d;
            lsu_type_e  <= lsu_type_d;
            alu_a_sel_e <= alu_a_sel_d;
            alu_b_sel_e <= alu_b_sel_d;
            reg_wen_e   <= reg_wen_d;
            mem_wr_e    <= mem_wr_d;
            mem_rd_e    <= mem_rd_d;
            wb_sel_e    <= wb_sel_d;
            prd_cnt_e   <= prd_cnt_d;
            prd_idx_e   <= prd_idx_d;
        end
    end

    // =================================================================== EX
    logic [1:0]  fwd_rs1, fwd_rs2;
    logic [31:0] rs1_fwd, rs2_fwd, alu_a, alu_b, alu_e, ex_result;
    logic [31:0] res_m;
    logic        valid_m, reg_wen_m;
    logic [4:0]  rd_m;
    logic        is_jump_e, is_cond_e, is_jal_e, taken_e, mispredict_e, upd_ok_e;
    logic        upd_valid_e, upd_cond_e;
    logic [31:0] target_e;
    logic [1:0]  upd_bht_e;

    forward_unit #(.FWD_EN(FWD_EN)) u_forward (
        .i_rs1_e  (rs1_e    ), .i_rs2_e(rs2_e),
        .i_valid_m(valid_m  ), .i_wen_m(reg_wen_m), .i_rd_m(rd_m),
        .i_valid_w(valid_w  ), .i_wen_w(reg_wen_w), .i_rd_w(rd_w),
        .o_fwd_rs1(fwd_rs1  ),
        .o_fwd_rs2(fwd_rs2  )
    );

    assign rs1_fwd = fwd_rs1[1] ? res_m : (fwd_rs1[0] ? wb_data : rs1_val_e);
    assign rs2_fwd = fwd_rs2[1] ? res_m : (fwd_rs2[0] ? wb_data : rs2_val_e);

    assign alu_a = alu_a_sel_e ? pc_e  : rs1_fwd;
    assign alu_b = alu_b_sel_e ? imm_e : rs2_fwd;

    alu u_alu (
        .i_op_a    (alu_a   ),
        .i_op_b    (alu_b   ),
        .i_alu_op  (alu_op_e),
        .o_alu_data(alu_e   )
    );

    bru u_bru (
        .i_bru_op     (bru_op_e     ),
        .i_rs1_data   (rs1_fwd      ),
        .i_rs2_data   (rs2_fwd      ),
        .i_pc4        (pc4_e        ),
        .i_alu_data   (alu_e        ),
        .i_prd_pc     (prd_pc_e     ),
        .i_prd_count  (prd_cnt_e    ),
        .o_is_jump    (is_jump_e    ),
        .o_is_cond    (is_cond_e    ),
        .o_is_jal     (is_jal_e     ),
        .o_taken      (taken_e      ),
        .o_mispredict (mispredict_e ),
        .o_redirect_pc(redirect_pc_e),
        .o_target     (target_e     ),
        .o_upd_valid  (upd_ok_e     ),
        .o_upd_bht    (upd_bht_e    )
    );

    assign flush_e     = valid_e & mispredict_e;     // kill IF/ID and ID/EX
    assign upd_valid_e = valid_e & upd_ok_e;
    assign upd_cond_e  = valid_e & is_cond_e;

    // value that will be written to rd (forwarded from EX/MEM)
    always_comb begin
        case (wb_sel_e)
            WB_PC4  : ex_result = pc4_e;
            WB_IMM  : ex_result = imm_e;
            default : ex_result = alu_e;
        endcase
    end

    // ---------------- branch predictor (lookup in IF, update from EX) ----------------
    predictor #(
        .N       (BTB_BITS),
        .M       (BHT_BITS),
        .USE_BTB (BTB_EN  ),
        .USE_BHT (BHT_EN  ),
        .GSHARE  (GSH_EN  )
    ) u_predictor (
        .i_clk       (i_clk        ),
        .i_rstn      (i_rstn       ),
        .i_rden      (fetch_en     ),
        .i_next_pc   (next_pc      ),
        .i_pc        (pc_q         ),
        .o_hit       (prd_hit_f    ),
        .o_taken     (prd_taken_f  ),
        .o_target    (prd_tgt_f    ),
        .o_count     (prd_cnt_f    ),
        .o_index     (prd_idx_f    ),
        .i_upd_valid (upd_valid_e  ),
        .i_upd_cond  (upd_cond_e   ),
        .i_upd_jal   (is_jal_e     ),
        .i_upd_taken (taken_e      ),
        .i_upd_pc    (pc_e         ),
        .i_upd_target(target_e     ),
        .i_upd_index (prd_idx_e    ),
        .i_upd_count (upd_bht_e    )
    );

    // =============================================================== EX/MEM
    logic [31:0] addr_m, st_data_m;
    logic        mem_wr_m, mem_rd_m, is_jump_m, mispred_m;
    logic [2:0]  lsu_type_m;

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            valid_m   <= 1'b0;
            res_m     <= '0;  addr_m <= '0;  st_data_m <= '0;
            rd_m      <= '0;  lsu_type_m <= '0;
            reg_wen_m <= 1'b0; mem_wr_m <= 1'b0; mem_rd_m <= 1'b0;
            is_jump_m <= 1'b0; mispred_m <= 1'b0;
        end else begin
            valid_m    <= valid_e;
            res_m      <= ex_result;
            addr_m     <= alu_e;
            st_data_m  <= rs2_fwd;
            rd_m       <= rd_e;
            lsu_type_m <= lsu_type_e;
            reg_wen_m  <= reg_wen_e;
            mem_wr_m   <= mem_wr_e;
            mem_rd_m   <= mem_rd_e;
            is_jump_m  <= is_jump_e;
            mispred_m  <= mispredict_e & is_jump_e;
        end
    end

    // ================================================================== MEM
    lsu_store u_lsu_store (
        .i_addr   (addr_m     ),
        .i_st_data(st_data_m  ),
        .i_type   (lsu_type_m ),
        .o_wdata  (o_bus_wdata),
        .o_bmsk   (o_bus_bmsk )
    );

    assign o_bus_addr = addr_m;
    assign o_bus_wren = valid_m & mem_wr_m;          // bubbles never write
    assign o_bus_rden = valid_m & mem_rd_m;          // read only for loads

    // =============================================================== MEM/WB
    logic [31:0] res_w, ld_data_w;
    logic        load_w, is_jump_w, mispred_w;
    logic [2:0]  lsu_type_w;
    logic [1:0]  offset_w;

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            valid_w   <= 1'b0;
            res_w     <= '0;  rd_w <= '0;  lsu_type_w <= '0;  offset_w <= '0;
            reg_wen_w <= 1'b0; load_w <= 1'b0; is_jump_w <= 1'b0; mispred_w <= 1'b0;
        end else begin
            valid_w    <= valid_m;
            res_w      <= res_m;
            rd_w       <= rd_m;
            lsu_type_w <= lsu_type_m;
            offset_w   <= addr_m[1:0];
            reg_wen_w  <= reg_wen_m;
            load_w     <= mem_rd_m;
            is_jump_w  <= is_jump_m;
            mispred_w  <= mispred_m;
        end
    end

    // =================================================================== WB
    lsu_load u_lsu_load (
        .i_offset    (offset_w   ),
        .i_type      (lsu_type_w ),
        .i_dmem_rdata(i_bus_rdata),
        .o_ld_data   (ld_data_w  )
    );

    assign wb_data = load_w ? ld_data_w : res_w;

    assign o_db_valid   = valid_w;
    assign o_db_branch  = valid_w & is_jump_w;
    assign o_db_mispred = valid_w & mispred_w;

    // ============================================================ hazards
    hazard_unit #(.FWD_EN(FWD_EN)) u_hazard (
        .i_valid_d  (valid_d  ), .i_rs1_d(rs1_d), .i_rs2_d(rs2_d),
        .i_use_rs1_d(use_rs1_d), .i_use_rs2_d(use_rs2_d),
        .i_valid_e  (valid_e  ), .i_wen_e(reg_wen_e), .i_load_e(mem_rd_e), .i_rd_e(rd_e),
        .i_valid_m  (valid_m  ), .i_wen_m(reg_wen_m), .i_rd_m(rd_m),
        .i_valid_w  (valid_w  ), .i_wen_w(reg_wen_w), .i_rd_w(rd_w),
        .o_stall    (stall_d  )
    );

endmodule

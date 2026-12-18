// ============================================================================
// bru: branch unit in the EX stage.
//   1. Resolve: evaluate the branch condition (jal / jalr are always taken).
//   2. Detect a misprediction: the real next PC differs from the next PC that
//      fetch used (i_prd_pc = PC + 4 when nothing was predicted).
//   3. Redirect fetch to the real next PC, and compute the predictor update
//      (target for the BTB, new 2-bit counter).
// ============================================================================
module bru (
    input  logic [3:0]  i_bru_op   ,
    input  logic [31:0] i_rs1_data ,   // after forwarding
    input  logic [31:0] i_rs2_data ,   // after forwarding
    input  logic [31:0] i_pc4      ,   // PC + 4 of this instruction
    input  logic [31:0] i_alu_data ,   // target computed by the ALU
    input  logic [31:0] i_prd_pc   ,   // next PC used at fetch
    input  logic [1:0]  i_prd_count,   // counter read at fetch
    output logic        o_is_jump  ,   // branch, jal or jalr
    output logic        o_is_cond  ,   // conditional branch
    output logic        o_is_jal   ,
    output logic        o_taken    ,
    output logic        o_mispredict,
    output logic [31:0] o_redirect_pc,
    output logic [31:0] o_target   ,
    output logic        o_upd_valid,   // branches and jal update the predictor
    output logic [1:0]  o_upd_bht
);
    localparam logic [3:0] BRU_NONE = 4'b0000;
    localparam logic [3:0] BRU_BEQ  = 4'b0001;
    localparam logic [3:0] BRU_BNE  = 4'b0010;
    localparam logic [3:0] BRU_BLT  = 4'b0011;
    localparam logic [3:0] BRU_BGE  = 4'b0100;
    localparam logic [3:0] BRU_BLTU = 4'b0101;
    localparam logic [3:0] BRU_BGEU = 4'b0110;
    localparam logic [3:0] BRU_JAL  = 4'b0111;
    localparam logic [3:0] BRU_JALR = 4'b1000;

    logic        is_unsigned, br_eq, br_lt;
    logic [31:0] next_pc;

    assign is_unsigned = (i_bru_op == BRU_BLTU) | (i_bru_op == BRU_BGEU);

    brc u_brc (
        .i_rs1_data   (i_rs1_data ),
        .i_rs2_data   (i_rs2_data ),
        .i_br_unsigned(is_unsigned),
        .o_br_equal   (br_eq      ),
        .o_br_less    (br_lt      )
    );

    always_comb begin
        case (i_bru_op)
            BRU_BEQ  : o_taken =  br_eq;
            BRU_BNE  : o_taken = ~br_eq;
            BRU_BLT  : o_taken =  br_lt;
            BRU_BGE  : o_taken = ~br_lt;
            BRU_BLTU : o_taken =  br_lt;
            BRU_BGEU : o_taken = ~br_lt;
            BRU_JAL  : o_taken = 1'b1;
            BRU_JALR : o_taken = 1'b1;
            default  : o_taken = 1'b0;
        endcase
    end

    assign o_is_jump   = (i_bru_op != BRU_NONE);
    assign o_is_jal    = (i_bru_op == BRU_JAL);
    assign o_is_cond   = o_is_jump & ~o_is_jal & ~(i_bru_op == BRU_JALR);
    assign o_upd_valid = o_is_cond | o_is_jal;      // jalr is never recorded

    assign o_target      = {i_alu_data[31:1], 1'b0};  // bit 0 cleared (jalr)
    assign next_pc       = o_taken ? o_target : i_pc4;
    assign o_redirect_pc = next_pc;
    assign o_mispredict  = (next_pc != i_prd_pc);

    // 2-bit saturating counter: 00 strong NT, 01 weak NT, 10 weak T, 11 strong T
    always_comb begin
        case ({o_taken, i_prd_count})
            3'b1_00 : o_upd_bht = 2'b01;
            3'b1_01 : o_upd_bht = 2'b10;
            3'b1_10 : o_upd_bht = 2'b11;
            3'b1_11 : o_upd_bht = 2'b11;
            3'b0_00 : o_upd_bht = 2'b00;
            3'b0_01 : o_upd_bht = 2'b00;
            3'b0_10 : o_upd_bht = 2'b01;
            default : o_upd_bht = 2'b10;
        endcase
    end

endmodule

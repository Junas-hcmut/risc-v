// ============================================================================
// decoder (ID stage): RV32I control signals for the pipeline.
// Same encoding as the Milestone 2 control unit, plus:
//   o_bru_op   : branch operation for the BRU in EX (spec Table 8)
//   o_mem_rd   : the instruction is a load (bus read enable in MEM)
//   o_use_rs1/2: the instruction really reads rs1 / rs2 (avoids false stalls)
// All outputs that change state are gated with o_insn_vld.
// ============================================================================
module decoder (
    input  logic [31:0] i_inst,
    output logic [3:0]  o_alu_op,
    output logic        o_alu_a_sel,   // 0: rs1, 1: pc
    output logic        o_alu_b_sel,   // 0: rs2, 1: imm
    output logic [2:0]  o_imm_sel,
    output logic [1:0]  o_wb_sel,      // 00 load, 01 ALU, 10 PC+4, 11 imm (LUI)
    output logic        o_reg_wen,
    output logic        o_mem_wr,
    output logic        o_mem_rd,
    output logic [2:0]  o_lsu_type,
    output logic [3:0]  o_bru_op,
    output logic        o_use_rs1,
    output logic        o_use_rs2,
    output logic        o_insn_vld
);
    localparam logic [6:0] OP_LOAD   = 7'b0000011;
    localparam logic [6:0] OP_STORE  = 7'b0100011;
    localparam logic [6:0] OP_BRANCH = 7'b1100011;
    localparam logic [6:0] OP_JALR   = 7'b1100111;
    localparam logic [6:0] OP_JAL    = 7'b1101111;
    localparam logic [6:0] OP_OP_IMM = 7'b0010011;
    localparam logic [6:0] OP_OP     = 7'b0110011;
    localparam logic [6:0] OP_LUI    = 7'b0110111;
    localparam logic [6:0] OP_AUIPC  = 7'b0010111;

    localparam logic [3:0] ALU_ADD = 4'b0000;
    localparam logic [3:0] ALU_SLL = 4'b0001;
    localparam logic [3:0] ALU_SRL = 4'b0101;
    localparam logic [3:0] ALU_SRA = 4'b1101;

    localparam logic [2:0] IMM_I = 3'b000;
    localparam logic [2:0] IMM_S = 3'b001;
    localparam logic [2:0] IMM_B = 3'b010;
    localparam logic [2:0] IMM_U = 3'b011;
    localparam logic [2:0] IMM_J = 3'b100;

    localparam logic [1:0] WB_LSU = 2'b00;
    localparam logic [1:0] WB_ALU = 2'b01;
    localparam logic [1:0] WB_PC4 = 2'b10;
    localparam logic [1:0] WB_IMM = 2'b11;

    localparam logic [3:0] BRU_NONE = 4'b0000;
    localparam logic [3:0] BRU_BEQ  = 4'b0001;
    localparam logic [3:0] BRU_BNE  = 4'b0010;
    localparam logic [3:0] BRU_BLT  = 4'b0011;
    localparam logic [3:0] BRU_BGE  = 4'b0100;
    localparam logic [3:0] BRU_BLTU = 4'b0101;
    localparam logic [3:0] BRU_BGEU = 4'b0110;
    localparam logic [3:0] BRU_JAL  = 4'b0111;
    localparam logic [3:0] BRU_JALR = 4'b1000;

    localparam logic [6:0] F7_ZERO = 7'b0000000;
    localparam logic [6:0] F7_ALT  = 7'b0100000;

    logic [6:0] opcode;
    logic [2:0] funct3;
    logic [6:0] funct7;
    logic       vld, reg_wen, mem_wr, mem_rd;
    logic [3:0] bru_op;

    assign opcode = i_inst[6:0];
    assign funct3 = i_inst[14:12];
    assign funct7 = i_inst[31:25];

    always_comb begin
        o_alu_op    = ALU_ADD;
        o_alu_a_sel = 1'b0;
        o_alu_b_sel = 1'b0;
        o_imm_sel   = IMM_I;
        o_wb_sel    = WB_ALU;
        o_lsu_type  = 3'b010;
        o_use_rs1   = 1'b0;
        o_use_rs2   = 1'b0;
        reg_wen     = 1'b0;
        mem_wr      = 1'b0;
        mem_rd      = 1'b0;
        bru_op      = BRU_NONE;
        vld         = 1'b0;

        case (opcode)
            OP_OP : begin
                reg_wen   = 1'b1;
                o_use_rs1 = 1'b1;
                o_use_rs2 = 1'b1;
                o_alu_op  = {funct7[5], funct3};
                vld       = (funct7 == F7_ZERO) ||
                            ((funct7 == F7_ALT) && ((funct3 == 3'b000) || (funct3 == 3'b101)));
            end

            OP_OP_IMM : begin
                reg_wen     = 1'b1;
                o_use_rs1   = 1'b1;
                o_alu_b_sel = 1'b1;
                case (funct3)
                    3'b001 : begin
                        o_alu_op = ALU_SLL;
                        vld      = (funct7 == F7_ZERO);
                    end
                    3'b101 : begin
                        o_alu_op = funct7[5] ? ALU_SRA : ALU_SRL;
                        vld      = (funct7 == F7_ZERO) || (funct7 == F7_ALT);
                    end
                    default : begin
                        o_alu_op = {1'b0, funct3};
                        vld      = 1'b1;
                    end
                endcase
            end

            OP_LOAD : begin
                reg_wen     = 1'b1;
                mem_rd      = 1'b1;
                o_use_rs1   = 1'b1;
                o_alu_b_sel = 1'b1;
                o_wb_sel    = WB_LSU;
                o_lsu_type  = funct3;
                vld         = (funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b010) ||
                              (funct3 == 3'b100) || (funct3 == 3'b101);
            end

            OP_STORE : begin
                mem_wr      = 1'b1;
                o_use_rs1   = 1'b1;
                o_use_rs2   = 1'b1;
                o_alu_b_sel = 1'b1;
                o_imm_sel   = IMM_S;
                o_lsu_type  = funct3;
                vld         = (funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b010);
            end

            OP_BRANCH : begin
                o_use_rs1   = 1'b1;
                o_use_rs2   = 1'b1;
                o_alu_a_sel = 1'b1;          // target = pc + imm
                o_alu_b_sel = 1'b1;
                o_imm_sel   = IMM_B;
                vld         = 1'b1;
                case (funct3)
                    3'b000  : bru_op = BRU_BEQ;
                    3'b001  : bru_op = BRU_BNE;
                    3'b100  : bru_op = BRU_BLT;
                    3'b101  : bru_op = BRU_BGE;
                    3'b110  : bru_op = BRU_BLTU;
                    3'b111  : bru_op = BRU_BGEU;
                    default : vld    = 1'b0;
                endcase
            end

            OP_JAL : begin
                reg_wen     = 1'b1;
                o_alu_a_sel = 1'b1;          // target = pc + imm
                o_alu_b_sel = 1'b1;
                o_imm_sel   = IMM_J;
                o_wb_sel    = WB_PC4;
                bru_op      = BRU_JAL;
                vld         = 1'b1;
            end

            OP_JALR : begin
                reg_wen     = 1'b1;
                o_use_rs1   = 1'b1;
                o_alu_b_sel = 1'b1;          // target = rs1 + imm
                o_wb_sel    = WB_PC4;
                bru_op      = BRU_JALR;
                vld         = (funct3 == 3'b000);
            end

            OP_LUI : begin
                reg_wen   = 1'b1;
                o_imm_sel = IMM_U;
                o_wb_sel  = WB_IMM;
                vld       = 1'b1;
            end

            OP_AUIPC : begin
                reg_wen     = 1'b1;
                o_alu_a_sel = 1'b1;
                o_alu_b_sel = 1'b1;
                o_imm_sel   = IMM_U;
                vld         = 1'b1;
            end

            default : vld = 1'b0;
        endcase
    end

    assign o_insn_vld = vld;
    assign o_reg_wen  = reg_wen & vld;
    assign o_mem_wr   = mem_wr  & vld;
    assign o_mem_rd   = mem_rd  & vld;
    assign o_bru_op   = vld ? bru_op : BRU_NONE;

endmodule

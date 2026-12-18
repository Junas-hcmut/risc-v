// ============================================================================
// hazard_unit: decides when the instruction in ID must wait (stall).
//   Without forwarding (config 1): stall while an older instruction in EX, MEM
//   or WB will write a register that ID reads (WB writes at the end of the
//   cycle and there is no WB -> ID bypass).
//   With forwarding (configs 2-5): stall only for load-use, a load in EX whose
//   rd is read by ID. All other cases are covered by forwarding.
// A match counts only if that stage holds a valid instruction that writes a
// register and rd is not x0.
// ============================================================================
module hazard_unit #(
    parameter bit FWD_EN = 1'b1
) (
    input  logic       i_valid_d , input logic [4:0] i_rs1_d, input logic [4:0] i_rs2_d,
    input  logic       i_use_rs1_d, input logic i_use_rs2_d,
    input  logic       i_valid_e , input logic i_wen_e, input logic i_load_e, input logic [4:0] i_rd_e,
    input  logic       i_valid_m , input logic i_wen_m, input logic [4:0] i_rd_m,
    input  logic       i_valid_w , input logic i_wen_w, input logic [4:0] i_rd_w,
    output logic       o_stall
);
    logic wr_e, wr_m, wr_w;
    logic hit_e, hit_m, hit_w;

    assign wr_e = i_valid_e & i_wen_e & (i_rd_e != 5'd0);
    assign wr_m = i_valid_m & i_wen_m & (i_rd_m != 5'd0);
    assign wr_w = i_valid_w & i_wen_w & (i_rd_w != 5'd0);

    assign hit_e = wr_e & ((i_use_rs1_d & (i_rd_e == i_rs1_d)) | (i_use_rs2_d & (i_rd_e == i_rs2_d)));
    assign hit_m = wr_m & ((i_use_rs1_d & (i_rd_m == i_rs1_d)) | (i_use_rs2_d & (i_rd_m == i_rs2_d)));
    assign hit_w = wr_w & ((i_use_rs1_d & (i_rd_w == i_rs1_d)) | (i_use_rs2_d & (i_rd_w == i_rs2_d)));

    assign o_stall = i_valid_d & (FWD_EN ? (hit_e & i_load_e) : (hit_e | hit_m | hit_w));

endmodule

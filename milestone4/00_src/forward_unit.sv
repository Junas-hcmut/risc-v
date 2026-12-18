// ============================================================================
// forward_unit: selects the newest value of rs1 / rs2 for the EX stage.
//   2'b10 : from EX/MEM (result of the instruction in MEM)
//   2'b01 : from MEM/WB (value being written back, including load data)
//   2'b00 : value read in ID
// The MEM stage has priority because it holds the younger producer.
// Disabled (always 00) in configuration 1.
// ============================================================================
module forward_unit #(
    parameter bit FWD_EN = 1'b1
) (
    input  logic [4:0] i_rs1_e, input logic [4:0] i_rs2_e,
    input  logic       i_valid_m, input logic i_wen_m, input logic [4:0] i_rd_m,
    input  logic       i_valid_w, input logic i_wen_w, input logic [4:0] i_rd_w,
    output logic [1:0] o_fwd_rs1,
    output logic [1:0] o_fwd_rs2
);
    logic wr_m, wr_w;

    assign wr_m = FWD_EN & i_valid_m & i_wen_m & (i_rd_m != 5'd0);
    assign wr_w = FWD_EN & i_valid_w & i_wen_w & (i_rd_w != 5'd0);

    assign o_fwd_rs1 = (wr_m & (i_rd_m == i_rs1_e)) ? 2'b10 :
                       (wr_w & (i_rd_w == i_rs1_e)) ? 2'b01 : 2'b00;
    assign o_fwd_rs2 = (wr_m & (i_rd_m == i_rs2_e)) ? 2'b10 :
                       (wr_w & (i_rd_w == i_rs2_e)) ? 2'b01 : 2'b00;

endmodule

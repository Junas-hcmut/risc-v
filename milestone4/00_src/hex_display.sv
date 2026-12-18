// ============================================================================
// hex_display: 8 thanh ghi R/W, moi thanh ghi 7 bit cho 1 digit (Table 7).
//   +0x00 HEX0, +0x04 HEX1, ..., +0x1C HEX7; bit [6:0] = segment g..a.
// Thanh ghi luu dung gia tri phan mem ghi (1 = sang). Chan LED 7 doan la
// active low nen chan ra = dao cua thanh ghi. Phan cung khong doi so -> BCD.
// 7 bit nam trong byte 0 nen chi byte mask bit 0 co tac dung.
// ============================================================================
module hex_display (
    input  logic        i_clk  ,
    input  logic        i_rstn ,
    input  logic [11:0] i_addr ,
    input  logic [31:0] i_wdata,
    input  logic [ 3:0] i_bmsk ,
    input  logic        i_wren ,
    input  logic        i_rden ,
    output logic [31:0] o_rdata,
    output logic [ 6:0] o_hex0 ,
    output logic [ 6:0] o_hex1 ,
    output logic [ 6:0] o_hex2 ,
    output logic [ 6:0] o_hex3 ,
    output logic [ 6:0] o_hex4 ,
    output logic [ 6:0] o_hex5 ,
    output logic [ 6:0] o_hex6 ,
    output logic [ 6:0] o_hex7
);

    logic [31:0] rdata_c;

    logic [6:0] hex_q [8];
    logic [2:0] idx;
    logic       in_range;          // offset 0x00 - 0x1C
    logic       we;

    assign in_range = (i_addr[11:5] == 7'h00);
    assign idx      = i_addr[4:2];
    assign we       = i_wren & in_range & i_bmsk[0];

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            hex_q[0] <= '0; hex_q[1] <= '0; hex_q[2] <= '0; hex_q[3] <= '0;
            hex_q[4] <= '0; hex_q[5] <= '0; hex_q[6] <= '0; hex_q[7] <= '0;
        end else if (we) begin
            hex_q[idx] <= i_wdata[6:0];
        end
    end

    // Chan active low: 0 lam sang segment
    assign o_hex0 = ~hex_q[0];
    assign o_hex1 = ~hex_q[1];
    assign o_hex2 = ~hex_q[2];
    assign o_hex3 = ~hex_q[3];
    assign o_hex4 = ~hex_q[4];
    assign o_hex5 = ~hex_q[5];
    assign o_hex6 = ~hex_q[6];
    assign o_hex7 = ~hex_q[7];

    assign rdata_c = in_range ? {25'b0, hex_q[idx]} : 32'h0;


    // Synchronous read (Milestone 4): sample at the edge when i_rden = 1,
    // hold the last value while i_rden = 0.
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn)     o_rdata <= 32'h0;
        else if (i_rden) o_rdata <= rdata_c;
    end

endmodule

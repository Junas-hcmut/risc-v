// ============================================================================
// led: 3 thanh ghi R/W cho LED do, xanh la, xanh duong (Table 5).
//   +0x0 LEDR [17:0]   +0x4 LEDG [7:0]   +0x8 LEDB [0]
// Bit khong dung doc 0 va bo qua khi ghi. Ghi byte/halfword theo byte mask.
// Offset khong co trong bang: doc 0, ghi bi bo qua.
// ============================================================================
module led (
    input  logic        i_clk  ,
    input  logic        i_rstn ,
    input  logic [11:0] i_addr ,
    input  logic [31:0] i_wdata,
    input  logic [ 3:0] i_bmsk ,
    input  logic        i_wren ,
    input  logic        i_rden ,
    output logic [31:0] o_rdata,
    output logic [31:0] o_ledr ,
    output logic [31:0] o_ledg ,
    output logic [31:0] o_ledb
);

    logic [31:0] rdata_c;

    logic [17:0] ledr_q;
    logic [ 7:0] ledg_q;
    logic        ledb_q;
    logic [31:0] bm;            // byte mask mo rong ra 32 bit
    logic        sel_r, sel_g, sel_b;

    assign bm    = {{8{i_bmsk[3]}}, {8{i_bmsk[2]}}, {8{i_bmsk[1]}}, {8{i_bmsk[0]}}};
    assign sel_r = (i_addr[11:2] == 10'h000);
    assign sel_g = (i_addr[11:2] == 10'h001);
    assign sel_b = (i_addr[11:2] == 10'h002);

    // Gia tri moi = byte duoc ghi lay tu wdata, byte con lai giu nguyen
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            ledr_q <= '0;
            ledg_q <= '0;
            ledb_q <= 1'b0;
        end else if (i_wren) begin
            if (sel_r) ledr_q <= (ledr_q & ~bm[17:0]) | (i_wdata[17:0] & bm[17:0]);
            if (sel_g) ledg_q <= (ledg_q & ~bm[ 7:0]) | (i_wdata[ 7:0] & bm[ 7:0]);
            if (sel_b) ledb_q <= (ledb_q & ~bm[0]   ) | (i_wdata[0]    & bm[0]   );
        end
    end

    assign o_ledr = {14'b0, ledr_q};
    assign o_ledg = {24'b0, ledg_q};
    assign o_ledb = {31'b0, ledb_q};

    // Doc to hop trong cung chu ky; doc khong lam thay doi thanh ghi nao
    assign rdata_c = ({32{sel_r}} & o_ledr)
                   | ({32{sel_g}} & o_ledg)
                   | ({32{sel_b}} & o_ledb);


    // Synchronous read (Milestone 4): sample at the edge when i_rden = 1,
    // hold the last value while i_rden = 0.
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn)     o_rdata <= 32'h0;
        else if (i_rden) o_rdata <= rdata_c;
    end

endmodule

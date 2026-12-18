// ============================================================================
// gpio_ctrl: 32 chan GPIO hai chieu (Table 10).
//   +0x0 GPIO_OUT R/W  gia tri dua ra moi chan output
//   +0x4 GPIO_DIR R/W  1 = output, 0 = input (sau reset moi chan la input)
//   +0x8 GPIO_IN  R    muc hien tai cua moi chan
// GPIO_IN: chan output tra gia tri MCU dang dua ra; chan input tra muc ben ngoai,
// qua bo dong bo 2 flip-flop (tre 2 chu ky, Figure 14).
// Bo dem ba trang thai (tri-state) nam o board wrapper, khong nam o day.
// ============================================================================
module gpio_ctrl (
    input  logic        i_clk     ,
    input  logic        i_rstn    ,
    input  logic [11:0] i_addr    ,
    input  logic [31:0] i_wdata   ,
    input  logic [ 3:0] i_bmsk    ,
    input  logic        i_wren    ,
    input  logic        i_rden    ,
    output logic [31:0] o_rdata   ,
    input  logic [31:0] i_gpio_in ,
    output logic [31:0] o_gpio_out,
    output logic [31:0] o_gpio_dir
);

    logic [31:0] rdata_c;

    logic [31:0] out_q, dir_q;
    logic [31:0] in_meta, in_q;
    logic [31:0] pin_level;
    logic [31:0] bm;
    logic        sel_out, sel_dir, sel_in;

    assign bm      = {{8{i_bmsk[3]}}, {8{i_bmsk[2]}}, {8{i_bmsk[1]}}, {8{i_bmsk[0]}}};
    assign sel_out = (i_addr[11:2] == 10'h000);
    assign sel_dir = (i_addr[11:2] == 10'h001);
    assign sel_in  = (i_addr[11:2] == 10'h002);

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            out_q   <= '0;
            dir_q   <= '0;
            in_meta <= '0;
            in_q    <= '0;
        end else begin
            if (i_wren & sel_out) out_q <= (out_q & ~bm) | (i_wdata & bm);
            if (i_wren & sel_dir) dir_q <= (dir_q & ~bm) | (i_wdata & bm);
            in_meta <= i_gpio_in;          // dong bo 2 FF
            in_q    <= in_meta;
        end
    end

    // Muc hien tai cua chan: output -> gia tri dang dua ra, input -> gia tri ngoai
    assign pin_level  = (dir_q & out_q) | (~dir_q & in_q);

    assign o_gpio_out = out_q;
    assign o_gpio_dir = dir_q;

    assign rdata_c = ({32{sel_out}} & out_q)
                   | ({32{sel_dir}} & dir_q)
                   | ({32{sel_in }} & pin_level);


    // Synchronous read (Milestone 4): sample at the edge when i_rden = 1,
    // hold the last value while i_rden = 0.
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn)     o_rdata <= 32'h0;
        else if (i_rden) o_rdata <= rdata_c;
    end

endmodule

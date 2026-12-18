// ============================================================================
// timer: bo dem len 64 bit (Table 9).
//   +0x0 CTRL     R/W  [0] EN, [1] CLR
//   +0x4 COUNT_LO R    count[31:0]
//   +0x8 COUNT_HI R    count[63:32]
// Moi chu ky ap dung luat dau tien khop:
//   1. Clear: chu ky co lenh ghi CLR = 1 -> count = 0 o cuoi chu ky do.
//   2. Count: EN = 1 -> count + 1.
//   3. Hold : EN = 0 -> giu nguyen.
// Tran o gia tri lon nhat thi quay ve 0.
//
// CLR la xung: chi co tac dung trong chu ky ghi, khong luu lai nen doc ra 0
// (Figure 12/13 ve CTRL[CLR] cao dung 1 chu ky). Neu CHECK_REG mong doc lai CLR
// thi doi clr_q thanh thanh ghi luu.
//
// Cong 1 khong dung toan tu '+': dung lai add_sub (Kogge-Stone) cua milestone 2,
// phan thap cong voi c_in = 1, carry ra cua phan thap noi vao c_in phan cao.
// ============================================================================
module timer (
    input  logic        i_clk  ,
    input  logic        i_rstn ,
    input  logic [11:0] i_addr ,
    input  logic [31:0] i_wdata,
    input  logic [ 3:0] i_bmsk ,
    input  logic        i_wren ,
    input  logic        i_rden ,
    output logic [31:0] o_rdata
);

    logic [31:0] rdata_c;

    logic        en_q;
    logic [31:0] cnt_lo_q, cnt_hi_q;
    logic [31:0] cnt_lo_inc, cnt_hi_inc;
    logic        carry_lo, carry_hi_unused;
    logic        sel_ctrl, sel_lo, sel_hi;
    logic        ctrl_we, clr;

    assign sel_ctrl = (i_addr[11:2] == 10'h000);
    assign sel_lo   = (i_addr[11:2] == 10'h001);
    assign sel_hi   = (i_addr[11:2] == 10'h002);

    // EN va CLR nam o byte 0 cua CTRL
    assign ctrl_we  = i_wren & sel_ctrl & i_bmsk[0];
    assign clr      = ctrl_we & i_wdata[1];

    // count + 1 tren 64 bit
    add_sub u_inc_lo (
        .x    (cnt_lo_q),
        .y    (32'h0),
        .c_in (1'b1),
        .s    (cnt_lo_inc),
        .c_out(carry_lo)
    );
    add_sub u_inc_hi (
        .x    (cnt_hi_q),
        .y    (32'h0),
        .c_in (carry_lo),
        .s    (cnt_hi_inc),
        .c_out(carry_hi_unused)      // tran 64 bit: quay ve 0
    );

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            en_q     <= 1'b0;
            cnt_lo_q <= '0;
            cnt_hi_q <= '0;
        end else begin
            if (ctrl_we) en_q <= i_wdata[0];

            if (clr) begin                 // luat 1: clear
                cnt_lo_q <= '0;
                cnt_hi_q <= '0;
            end else if (en_q) begin       // luat 2: count
                cnt_lo_q <= cnt_lo_inc;
                cnt_hi_q <= cnt_hi_inc;
            end                            // luat 3: hold
        end
    end

    assign rdata_c = ({32{sel_ctrl}} & {31'b0, en_q})
                   | ({32{sel_lo  }} & cnt_lo_q)
                   | ({32{sel_hi  }} & cnt_hi_q);


    // Synchronous read (Milestone 4): sample at the edge when i_rden = 1,
    // hold the last value while i_rden = 0.
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn)     o_rdata <= 32'h0;
        else if (i_rden) o_rdata <= rdata_c;
    end

endmodule

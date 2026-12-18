// ============================================================================
// de2_top: board wrapper cho kit Terasic DE2 (Cyclone II EP2C35F672C6).
// Ten port trung voi DE2_pin_assignment.qsf cua TA (CLOCK_50, KEY, SW, LEDR,
// LEDG, HEX0..HEX7, GPIO_0) nen dung lai duoc pin assignment.
//
// Wrapper CHI chua phan "noi day voi board":
//   1. Clock        : CLK_SEL chon clk_mcu = 50 / 25 / 12.5 MHz.
//   2. Reset        : SW[17] = 0 -> reset, SW[17] = 1 -> chay. SW17 duoc loc nhieu
//                     (debounce) roi dong bo theo clk_mcu.
//   3. Dong bo hoa  : SW, KEY qua 2 FF truoc khi loc nhieu.
//   4. Chong doi    : debounce cho KEY va SW (mau moi 65536 chu ky, 3 mau giong nhau).
//   5. GPIO 3 trang thai tren header GPIO_0: dir = 1 -> output, dir = 0 -> Z.
// Khong co logic ung dung o day: ung dung viet bang assembly, nap vao IMEM.
//
// DE2 co du 18 SW, 18 LEDR, 9 LEDG, 8 HEX, 4 KEY nen dung het I/O cua MCU:
//   LEDG[7:0] = thanh ghi LEDG, LEDG[8] = thanh ghi LEDB (DE2 khong co LED xanh duong).
// ============================================================================
module de2_top #(
    // 0: clk_mcu = CLOCK_50 (50 MHz), 1: 25 MHz (50/2), 2: 12.5 MHz (50/4).
    // File .sdc da khai bao ca ba clock.
    parameter int CLK_SEL = 2
) (
    input  logic        CLOCK_50,
    input  logic [ 3:0] KEY     ,     // active low, 0 khi nhan
    input  logic [17:0] SW      ,
    output logic [17:0] LEDR    ,
    output logic [ 8:0] LEDG    ,
    output logic [ 6:0] HEX0    ,     // active low
    output logic [ 6:0] HEX1    ,
    output logic [ 6:0] HEX2    ,
    output logic [ 6:0] HEX3    ,
    output logic [ 6:0] HEX4    ,
    output logic [ 6:0] HEX5    ,
    output logic [ 6:0] HEX6    ,
    output logic [ 6:0] HEX7    ,
    inout  wire  [35:0] GPIO_0
);

    // ------------------------------------------------------------------
    // 1. Chia clock: moi flip-flop lat (toggle) chia doi tan so, khong can bo dem.
    // ------------------------------------------------------------------
    logic clk_d2_q = 1'b0;
    logic clk_d4_q = 1'b0;
    logic clk_mcu;

    always @(posedge CLOCK_50) clk_d2_q <= ~clk_d2_q;   // 25   MHz
    always @(posedge clk_d2_q) clk_d4_q <= ~clk_d4_q;   // 12.5 MHz

    assign clk_mcu = (CLK_SEL == 0) ? CLOCK_50 : ((CLK_SEL == 1) ? clk_d2_q : clk_d4_q);

    // ------------------------------------------------------------------
    // 2. Reset tu SW17, DA LOC NHIEU: SW17 di qua bo debounce (2 FF + 3 mau)
    //    roi moi tao reset, nen gai nhieu ngan tren chan khong reset duoc MCU.
    //    por_n_q: power-on reset 1 chu ky cho chinh bo debounce nay.
    // ------------------------------------------------------------------
    logic por_n_q    = 1'b0;
    logic rst_meta_q = 1'b0;
    logic rstn_q     = 1'b0;
    logic sw17_clean;

    always @(posedge clk_mcu) por_n_q <= 1'b1;

    debounce #(.W(1)) u_db_rst (
        .i_clk      (clk_mcu   ),
        .i_rstn     (por_n_q   ),
        .i_rst_value(1'b0      ),
        .i_raw      (SW[17]    ),
        .o_clean    (sw17_clean)
    );

    always @(posedge clk_mcu) begin
        rst_meta_q <= sw17_clean;
        rstn_q     <= rst_meta_q;
    end

    // ------------------------------------------------------------------
    // 3 + 4. Dong bo hoa va chong doi cho KEY, SW.
    //    KEY giu muc cua chan (active low); milestone3/sw_btn tu dao thanh 1 = nhan.
    // ------------------------------------------------------------------
    logic [ 3:0] key_clean;
    logic [17:0] sw_clean;

    debounce #(.W(4)) u_db_key (
        .i_clk  (clk_mcu  ),
        .i_rstn (rstn_q   ),
        .i_rst_value(1'b1 ),   // nut nha ra = 1
        .i_raw  (KEY      ),
        .o_clean(key_clean)
    );

    debounce #(.W(18)) u_db_sw (
        .i_clk  (clk_mcu  ),
        .i_rstn (rstn_q   ),
        .i_rst_value(1'b0 ),
        .i_raw  (SW       ),
        .o_clean(sw_clean )
    );

    // ------------------------------------------------------------------
    // MCU
    // ------------------------------------------------------------------
    logic [31:0] ledr, ledg, ledb;
    logic [31:0] gpio_in, gpio_out, gpio_dir;
    logic        ev_valid, pr_valid, halt, db_valid, db_branch, db_mispred;
    logic [31:0] ev_data;
    logic [ 7:0] pr_char;

    milestone4 u_mcu (
        .i_clk         (clk_mcu            ),
        .i_rstn        (rstn_q             ),
        .i_sw          (sw_clean           ),
        .i_key         (key_clean          ),
        .o_ledr        (ledr               ),
        .o_ledg        (ledg               ),
        .o_ledb        (ledb               ),
        .o_hex0        (HEX0               ),
        .o_hex1        (HEX1               ),
        .o_hex2        (HEX2               ),
        .o_hex3        (HEX3               ),
        .o_hex4        (HEX4               ),
        .o_hex5        (HEX5               ),
        .o_hex6        (HEX6               ),
        .o_hex7        (HEX7               ),
        .i_gpio_in     (gpio_in            ),
        .o_gpio_out    (gpio_out           ),
        .o_gpio_dir    (gpio_dir           ),
        .o_event_valid (ev_valid           ),
        .o_event_data  (ev_data            ),
        .o_print_valid (pr_valid           ),
        .o_print_char  (pr_char            ),
        .o_halt        (halt               ),
        .o_db_valid    (db_valid           ),
        .o_db_branch   (db_branch          ),
        .o_db_mispred  (db_mispred         )
    );

    assign LEDR = ledr[17:0];
    assign LEDG = {ledb[0], ledg[7:0]};

    // ------------------------------------------------------------------
    // 5. GPIO ba trang thai: 32 bit thap cua GPIO_0; GPIO_0[35:32] de trong (Z).
    // ------------------------------------------------------------------
    // Mang instance (instance array): 32 bo dem ba trang thai, moi bit 1 cai.
    tribuf u_gpio_buf [31:0] (
        .i_oe  (gpio_dir   ),
        .i_d   (gpio_out   ),
        .io_pad(GPIO_0[31:0])
    );
    assign GPIO_0[35:32] = 4'bzzzz;
    assign gpio_in       = GPIO_0[31:0];   // gpio_ctrl tu dong bo 2 FF

endmodule


// ============================================================================
// debounce: chong doi phim/switch.
//   - Dong bo 2 FF.
//   - Lay mau moi 65536 chu ky (~5.2 ms o 12.5 MHz): tick = carry ra cua bo dem
//     16 bit. Bo dem dung add_sub (khong dung '+'): x = {16'hFFFF, cnt}, y = 0,
//     c_in = 1 -> s[15:0] = cnt + 1, c_out = 1 dung khi cnt = 16'hFFFF.
//   - Giu 3 mau gan nhat; ngo ra chi doi khi ca 3 mau giong nhau
//     (len 1 khi ca 3 = 1, xuong 0 khi ca 3 = 0, con lai giu nguyen).
// ============================================================================
module debounce #(
    parameter int W = 4
) (
    input  logic         i_clk      ,
    input  logic         i_rstn     ,
    input  logic         i_rst_value,
    input  logic [W-1:0] i_raw      ,
    output logic [W-1:0] o_clean
);

    logic [W-1:0] meta_q, sync_q;
    logic [W-1:0] s1_q, s2_q, s3_q;
    logic [15:0]  cnt_q;
    logic [31:0]  cnt_sum;
    logic         tick;

    add_sub u_tick (
        .x    ({16'hFFFF, cnt_q}),
        .y    (32'h0            ),
        .c_in (1'b1             ),
        .s    (cnt_sum          ),
        .c_out(tick             )
    );

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            meta_q  <= {W{i_rst_value}};
            sync_q  <= {W{i_rst_value}};
            s1_q    <= {W{i_rst_value}};
            s2_q    <= {W{i_rst_value}};
            s3_q    <= {W{i_rst_value}};
            o_clean <= {W{i_rst_value}};
            cnt_q   <= '0;
        end else begin
            meta_q <= i_raw;
            sync_q <= meta_q;
            cnt_q  <= cnt_sum[15:0];
            if (tick) begin
                s1_q    <= sync_q;
                s2_q    <= s1_q;
                s3_q    <= s2_q;
            end
            o_clean <= (s1_q & s2_q & s3_q) | (o_clean & (s1_q | s2_q | s3_q));
        end
    end

endmodule


// ============================================================================
// tribuf: bo dem ba trang thai 1 bit. i_oe = 1 -> dua i_d ra chan; 0 -> chan Z
// (de thiet bi ngoai dieu khien, MCU doc vao qua GPIO_IN).
// ============================================================================
module tribuf (
    input  logic i_oe  ,
    input  logic i_d   ,
    inout  wire  io_pad
);
    assign io_pad = i_oe ? i_d : 1'bz;
endmodule

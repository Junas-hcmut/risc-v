`timescale 1ns/100ps

module tb_de2_top;

    logic        clk = 1'b0;
    logic [ 3:0] key = 4'hF;
    logic [17:0] sw  = 18'h20000;
    wire  [17:0] ledr;
    wire  [ 8:0] ledg;
    wire  [ 6:0] hex0, hex1, hex2, hex3, hex4, hex5, hex6, hex7;
    wire  [35:0] gpio;

    int pass_cnt = 0;
    int fail_cnt = 0;

    logic [6:0] seg [16];
    initial begin
        seg[ 0] = 7'h3F; seg[ 1] = 7'h06; seg[ 2] = 7'h5B; seg[ 3] = 7'h4F;
        seg[ 4] = 7'h66; seg[ 5] = 7'h6D; seg[ 6] = 7'h7D; seg[ 7] = 7'h07;
        seg[ 8] = 7'h7F; seg[ 9] = 7'h6F; seg[10] = 7'h77; seg[11] = 7'h7C;
        seg[12] = 7'h39; seg[13] = 7'h5E; seg[14] = 7'h79; seg[15] = 7'h71;
    end

    always #10 clk = ~clk;

    de2_top #(.CLK_SEL(2)) dut (
        .CLOCK_50 (clk ),
        .KEY      (key ),
        .SW       (sw  ),
        .LEDR     (ledr),
        .LEDG     (ledg),
        .HEX0     (hex0),
        .HEX1     (hex1),
        .HEX2     (hex2),
        .HEX3     (hex3),
        .HEX4     (hex4),
        .HEX5     (hex5),
        .HEX6     (hex6),
        .HEX7     (hex7),
        .GPIO_0   (gpio)
    );

    task automatic mcu_cycles(input int n);
        repeat (n) @(posedge dut.clk_mcu);
    endtask

    task automatic settle();
`ifdef REAL_DEBOUNCE
        mcu_cycles(4 * 65536 + 300);
`else
        mcu_cycles(300);
`endif
    endtask

    task automatic check(input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got === exp) begin
            pass_cnt++;
            $display("PASS  %-46s got = 0x%02h", name, got);
        end else begin
            fail_cnt++;
            $display("FAIL  %-46s got = 0x%02h  exp = 0x%02h  @ %0t ns", name, got, exp, $time);
        end
    endtask

    task automatic check_hex(input string name, input logic [6:0] got, input logic [6:0] exp);
        check(name, {25'b0, got}, {25'b0, exp});
    endtask

    task automatic deposit_timer(input logic [31:0] value);
        @(negedge dut.clk_mcu);
        force dut.u_mcu.u_timer.cnt_lo_q = value;
        #1;
        release dut.u_mcu.u_timer.cnt_lo_q;
    endtask

    task automatic deposit_a0(input logic [31:0] value);
        logic [31:1][31:0] rf;
        @(negedge dut.clk_mcu);
        rf     = dut.u_mcu.u_core.u_regfile.reg_q;
        rf[10] = value;
        // hold the value for 100 cycles so that addi a0 instructions already
        // in the pipeline (computed from the old a0) cannot overwrite it
        force dut.u_mcu.u_core.u_regfile.reg_q = rf;
        repeat (100) @(negedge dut.clk_mcu);
        release dut.u_mcu.u_core.u_regfile.reg_q;
    endtask

    logic [17:0] sw_pat [5];
    initial begin
        sw_pat[0] = 18'h2AAAA;
        sw_pat[1] = 18'h35555;
        sw_pat[2] = 18'h3FFFF;
        sw_pat[3] = 18'h20000;
        sw_pat[4] = 18'h2007F;
    end

    initial begin
`ifndef REAL_DEBOUNCE
        force dut.u_db_sw.tick  = 1'b1;
        force dut.u_db_key.tick = 1'b1;
        force dut.u_db_rst.tick = 1'b1;
`endif
        settle();
        settle();

        $display("");
        $display("==== TEST 1+2: SW -> LEDR, SW[6:0] -> HEX0, SW0 -> LEDG8 ====");
        foreach (sw_pat[i]) begin
            sw = sw_pat[i];
            settle();
            check($sformatf("LEDR   (SW = 0x%05h)", sw), ledr, sw);
            check_hex($sformatf("HEX0   (SW = 0x%05h)", sw), hex0, ~sw[6:0]);
            check($sformatf("LEDG8  (SW = 0x%05h)", sw), ledg[8], sw[0]);
        end

        $display("");
        $display("==== TEST 3: KEY -> HEX1 ====");
        for (int i = 0; i < 4; i++) begin
            key = ~(4'b0001 << i);
            settle();
            check_hex($sformatf("HEX1   (KEY%0d pressed)", i), hex1, ~{3'b000, 4'b0001 << i});
            check($sformatf("LEDG   (KEY%0d pressed)", i), ledg[3:0], 4'b0001 << i);
            key = 4'hF;
            settle();
            check_hex($sformatf("HEX1   (KEY%0d released)", i), hex1, 7'h7F);
        end
        key = 4'b0000;
        settle();
        check_hex("HEX1   (KEY0..3 pressed)", hex1, ~7'h0F);
        key = 4'hF;
        settle();

        $display("");
        $display("==== TEST 4: Timer -> HEX2 ====");
        deposit_timer(32'h003F_FF00);
        mcu_cycles(100);
        check_hex("HEX2   (COUNT_LO[28:22] = 0)", hex2, 7'h7F);
        mcu_cycles(400);
        check_hex("HEX2   (COUNT_LO[28:22] = 1)", hex2, ~7'h01);
        deposit_timer(32'h1FFF_FF00);
        mcu_cycles(100);
        check_hex("HEX2   (COUNT_LO[28:22] = 0x7F)", hex2, ~7'h7F);
        mcu_cycles(400);
        check_hex("HEX2   (COUNT_LO[28:22] wraps to 0)", hex2, 7'h7F);

        $display("");
        $display("==== TEST 5: HEX3 = 8 ====");
        check_hex("HEX3   (all segments on)", hex3, 7'h00);
        check_hex("HEX7   (all segments on)", hex7, 7'h00);

        $display("");
        $display("==== TEST 6: SW[3:0] -> HEX4 (lookup table in DMEM) ====");
        for (int v = 0; v < 16; v++) begin
            sw = {10'b10_0000_0000, v[3:0], v[3:0]};
            settle();
            check_hex($sformatf("HEX4   (SW[3:0] = %X)", v), hex4, ~seg[v]);
            check_hex($sformatf("HEX6   (SW[7:4] = %X)", v), hex6, ~seg[v]);
        end

        $display("");
        $display("==== TEST 7: loop counter -> HEX5 ====");
        deposit_a0(32'h000F_FF00);
        mcu_cycles(100);
        check_hex("HEX5   (a0[26:20] = 0)", hex5, 7'h7F);
        mcu_cycles(30000);
        check_hex("HEX5   (a0[26:20] = 1)", hex5, ~7'h01);

        $display("");
        $display("==== TEST 8: GPIO pins released (DIR = 0) ====");
        check("GPIO   high-Z", (gpio === {36{1'bz}}), 1'b1);

        $display("");
        $display("==== TEST 9: SW17 = 0 resets the MCU ====");
        sw = 18'h0007F;
        mcu_cycles(20);
        check("LEDR   during reset", ledr, 18'h00000);
        check("LEDG   during reset", ledg, 9'h000);
        check_hex("HEX0   during reset", hex0, 7'h7F);
        check_hex("HEX3   during reset", hex3, 7'h7F);
        check_hex("HEX4   during reset", hex4, 7'h7F);
        check_hex("HEX7   during reset", hex7, 7'h7F);
        sw = 18'h2007F;
        settle();
        check("LEDR   after reset released", ledr, 18'h2007F);
        check_hex("HEX3   after reset released", hex3, 7'h00);

        $display("");
        $display("==================================================");
        $display("DE2 KIT SMOKE TEST: %0d passed, %0d failed", pass_cnt, fail_cnt);
        $display("RESULT = %s", (fail_cnt == 0) ? "PASS" : "FAIL");
        $display("==================================================");
        $finish;
    end

    initial begin
`ifdef REAL_DEBOUNCE
        #3s;
`else
        #50ms;
`endif
        $display("TIMEOUT");
        $finish;
    end

endmodule

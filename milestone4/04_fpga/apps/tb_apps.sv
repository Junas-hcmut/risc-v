// ============================================================================
// tb_apps: board-level test of apps.s (Full calculator + Square root) on the
// DE10-Standard wrapper (default) or the DE2 wrapper (+define+DE2).
// Drives SW / KEY like a person at the board and reads the 7-segment pins
// back as text (HEX5 ... HEX0).
// ============================================================================
`timescale 1ns/100ps

module tb_apps;

    logic clk = 1'b0;
    always #10 clk = ~clk;               // 50 MHz board clock

    logic [3:0] key = 4'hF;              // active low
    logic       rst_sw = 1'b1;           // reset switch: 1 = run
    logic [8:0] data_sw = '0;            // SW[8:0]
    int pass_cnt = 0, fail_cnt = 0;

`ifdef DE2
    wire [17:0] ledr; wire [8:0] ledg; wire [6:0] hex [8]; wire [35:0] gpio;
    de2_top dut (.CLOCK_50(clk), .KEY(key), .SW({rst_sw, 8'b0, data_sw}),
                 .LEDR(ledr), .LEDG(ledg),
                 .HEX0(hex[0]), .HEX1(hex[1]), .HEX2(hex[2]), .HEX3(hex[3]),
                 .HEX4(hex[4]), .HEX5(hex[5]), .HEX6(hex[6]), .HEX7(hex[7]),
                 .GPIO_0(gpio));
`else
    wire [9:0] ledr; wire [6:0] hex [6]; wire [35:0] gpio;
    de10_top dut (.CLOCK_50(clk), .KEY(key), .SW({rst_sw, data_sw}), .LEDR(ledr),
                  .HEX0(hex[0]), .HEX1(hex[1]), .HEX2(hex[2]), .HEX3(hex[3]),
                  .HEX4(hex[4]), .HEX5(hex[5]), .GPIO(gpio));
`endif

    // segment code (1 = on) -> character
    function automatic string ch(input logic [6:0] s);
        case (s)
            7'h3F: return "0"; 7'h06: return "1"; 7'h5B: return "2"; 7'h4F: return "3";
            7'h66: return "4"; 7'h6D: return "5"; 7'h7D: return "6"; 7'h07: return "7";
            7'h7F: return "8"; 7'h6F: return "9"; 7'h00: return " "; 7'h40: return "-";
            7'h77: return "A"; 7'h7C: return "b"; 7'h5E: return "d"; 7'h79: return "E";
            7'h50: return "r"; 7'h1C: return "u"; 7'h73: return "P"; 7'h67: return "q";
            7'h5C: return "o"; 7'h78: return "t"; 7'h48: return "=";
            default: return "?";
        endcase
    endfunction

    function automatic string display();      // HEX5 ... HEX0
        string s = "";
        for (int i = 5; i >= 0; i--) s = {s, ch(~hex[i])};
        return s;
    endfunction

    task automatic wait_mcu(input int n);
        repeat (n) @(posedge dut.clk_mcu);
    endtask

    // one main-loop pass is < 2000 cycles; wait a few passes
    task automatic settle(); wait_mcu(8000); endtask

    task automatic check(input string what, input string exp);
        string got = display();
        if (got == exp) begin
            pass_cnt++; $display("PASS  %-34s [%s]", what, got);
        end else begin
            fail_cnt++; $display("FAIL  %-34s [%s]  expected [%s]", what, got, exp);
        end
    endtask

    task automatic set_sw(input int v); data_sw = v[8:0]; settle(); endtask

    task automatic press(input int k);
        key[k] = 1'b0; settle();
        key[k] = 1'b1; settle();
    endtask

    // full calculation: A, op, B, then KEY0
    task automatic calc(input int a, input int op, input int b, input string exp);
        set_sw(a);  press(0);
        set_sw(op); press(0);
        set_sw(b);  press(0);
        check($sformatf("%0d op%0d %0d", a, op, b), exp);
    endtask

    initial begin
`ifndef REAL_DEBOUNCE
        force dut.u_db_sw.tick  = 1'b1;   // debounce sample every cycle in sim
        force dut.u_db_key.tick = 1'b1;
        force dut.u_db_rst.tick = 1'b1;
`endif
        settle();

        $display("==== Calculator: entering A ====");
        set_sw(5);      check("A = 5",        "A    5");
        set_sw(9'h1FF); check("A = -1",       "A   -1");
        set_sw(9'h100); check("A = -256",     "A -256");
        set_sw(255);    check("A = 255",      "A  255");
        if (ledr[9:0] !== 10'h0FF) begin fail_cnt++; $display("FAIL  LEDR = %h", ledr[9:0]); end
        else begin pass_cnt++; $display("PASS  LEDR = SW[8:0], LEDR9 = 0"); end

        $display("==== Calculator: operation names ====");
        set_sw(0); press(0);
        set_sw(0); check("op 00", "Add   ");
        set_sw(1); check("op 01 (S looks like 5)", "5ub   ");
        set_sw(2); check("op 10", "Pr0d  ");
        set_sw(3); check("op 11", "quot  ");
        set_sw(1); press(0);
        set_sw(9'h1F9); check("B = -7", "b   -7");
        press(2);       check("KEY2 clears -> step A", "A   -7");

        $display("==== Calculator: + - x ====");
        calc(123, 0, 45,        "   168");
        press(0);
        calc(9'h100, 1, 255,    "  -511");   // -256 - 255
        press(0);
        calc(9'h100, 2, 9'h100, " 65536");   // -256 x -256
        press(0);
        calc(9'h100, 2, 255,    "-65280");   // -256 x 255
        press(0);
        calc(7, 2, 9'h1F7,      "   -63");   // 7 x -9
        press(0);
        calc(0, 2, 255,         "     0");
        press(0);
        calc(9'h1FF, 0, 1,      "     0");   // -1 + 1

        $display("==== Calculator: division ====");
        press(0);
        calc(9'h101, 3, 7,      "q  -36");   // -255 / 7
        press(1); check("KEY1 -> remainder", "r   -3");
        press(1); check("KEY1 -> quotient",  "q  -36");
        press(0);
        calc(255, 3, 9'h100,    "q    0");   // 255 / -256
        press(1); check("remainder", "r  255");
        press(0);
        calc(9'h100, 3, 9'h1FF, "q  256");   // -256 / -1
        press(0);
        calc(100, 3, 0,         "Err   ");   // divide by zero

        $display("==== Square root (KEY3) ====");
        press(3);
        set_sw(0);   check("sqrt 0",   "  0= 0");
        set_sw(1);   check("sqrt 1",   "  1= 1");
        set_sw(15);  check("sqrt 15",  " 15= 3");
        set_sw(16);  check("sqrt 16",  " 16= 4");
        set_sw(400); check("sqrt 400", "400=20");
        set_sw(483); check("sqrt 483", "483=21");
        set_sw(484); check("sqrt 484", "484=22");
        set_sw(511); check("sqrt 511", "511=22");
        if (ledr[9] !== 1'b1) begin fail_cnt++; $display("FAIL  LEDR9 should be 1"); end
        else begin pass_cnt++; $display("PASS  LEDR9 = 1 in square root app"); end

        $display("==== Back to calculator, then reset ====");
        press(3);
        set_sw(42); check("KEY3 -> calculator", "A   42");
        press(0);   check("step op (SW[1:0]=10)", "Pr0d  ");
        rst_sw = 1'b0; settle();
        rst_sw = 1'b1; settle();
        check("after reset -> step A", "A   42");

        $display("");
        $display("TOTAL: %0d PASS, %0d FAIL -> %s", pass_cnt, fail_cnt,
                 (fail_cnt == 0) ? "ALL PASS" : "FAILED");
        $finish;
    end

    initial begin
        #400ms; $display("TIMEOUT"); $finish;
    end

endmodule

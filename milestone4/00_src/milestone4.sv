// ============================================================================
// milestone4: pipelined MCU = 5-stage pipeline + synchronous IMEM + simple bus
// (one-cycle read latency) + DMEM + LED + HEX + SW/KEY + Timer + GPIO +
// testbench device. Memory map and devices are the same as Milestone 3.
// Memory sizes come from the makefile; the defaults below are used only by the
// FPGA build (IMEM 32 KiB, DMEM 16 KiB, program in 4B format with IMEM_4B).
// ============================================================================
`ifndef IMEM_ADDR_WIDTH
    `define IMEM_ADDR_WIDTH 15
`endif
`ifndef DMEM_ADDR_WIDTH
    `define DMEM_ADDR_WIDTH 14
`endif
`ifndef PROGRAMFILE
    `define PROGRAMFILE "app_4b.hex"
`endif

module milestone4 (
    input  logic        i_clk         ,
    input  logic        i_rstn        ,
    // Switch & Button
    input  logic [17:0] i_sw          ,
    input  logic [ 3:0] i_key         ,
    // LED
    output logic [31:0] o_ledr        ,
    output logic [31:0] o_ledg        ,
    output logic [31:0] o_ledb        ,
    // HEX
    output logic [ 6:0] o_hex0        ,
    output logic [ 6:0] o_hex1        ,
    output logic [ 6:0] o_hex2        ,
    output logic [ 6:0] o_hex3        ,
    output logic [ 6:0] o_hex4        ,
    output logic [ 6:0] o_hex5        ,
    output logic [ 6:0] o_hex6        ,
    output logic [ 6:0] o_hex7        ,
    // GPIO
    input  logic [31:0] i_gpio_in     ,
    output logic [31:0] o_gpio_out    ,
    output logic [31:0] o_gpio_dir    ,
    // Debug Interface
    output logic        o_event_valid ,
    output logic [31:0] o_event_data  ,
    output logic        o_print_valid ,
    output logic [ 7:0] o_print_char  ,
    output logic        o_halt        ,
    output logic        o_db_valid    , // Retired instruction is valid
    output logic        o_db_branch   , // Retired instruction is a branch/jump
    output logic        o_db_mispred    // Retired branch/jump was mispredicted
);

    // core <-> IMEM
    logic [31:0] imem_addr, imem_rdata;
    logic        imem_rden;
    // core <-> bus
    logic [31:0] core_bus_addr, core_bus_wdata, bus_core_rdata;
    logic [ 3:0] core_bus_bmsk;
    logic        core_bus_wren, core_bus_rden;
    // bus -> devices
    logic [31:0] dev_addr, dev_wdata;
    logic [11:0] dev_offset;
    logic [ 3:0] dev_bmsk;
    logic        dmem_wren, led_wren, hex_wren, timer_wren, gpio_wren, tb_wren;
    logic        dmem_rden, led_rden, hex_rden, sw_rden, key_rden, timer_rden, gpio_rden;
    logic [31:0] dmem_rdata, led_rdata, hex_rdata, sw_rdata, key_rdata, timer_rdata, gpio_rdata;

    pipeline u_core (
        .i_clk       (i_clk         ),
        .i_rstn      (i_rstn        ),
        .o_imem_addr (imem_addr     ),
        .o_imem_rden (imem_rden     ),
        .i_imem_rdata(imem_rdata    ),
        .o_bus_addr  (core_bus_addr ),
        .o_bus_wdata (core_bus_wdata),
        .o_bus_bmsk  (core_bus_bmsk ),
        .o_bus_wren  (core_bus_wren ),
        .o_bus_rden  (core_bus_rden ),
        .i_bus_rdata (bus_core_rdata),
        .o_db_valid  (o_db_valid    ),
        .o_db_branch (o_db_branch   ),
        .o_db_mispred(o_db_mispred  )
    );

    imem #(
        .START_ADDR  (32'h8000_0000   ),
        .ADDR_WIDTH  (`IMEM_ADDR_WIDTH),
        .PROGRAMFILE (`PROGRAMFILE    )
    ) u_imem (
        .i_clk  (i_clk     ),
        .i_rden (imem_rden ),
        .i_addr (imem_addr ),
        .o_data (imem_rdata)
    );

    simple_bus u_bus (
        .i_clk        (i_clk         ),
        .i_rstn       (i_rstn        ),
        .i_core_addr  (core_bus_addr ),
        .i_core_wdata (core_bus_wdata),
        .i_core_bmsk  (core_bus_bmsk ),
        .i_core_wren  (core_bus_wren ),
        .i_core_rden  (core_bus_rden ),
        .o_core_rdata (bus_core_rdata),
        .o_dev_addr   (dev_addr      ),
        .o_dev_offset (dev_offset    ),
        .o_dev_wdata  (dev_wdata     ),
        .o_dev_bmsk   (dev_bmsk      ),
        .o_dmem_wren  (dmem_wren     ),
        .o_led_wren   (led_wren      ),
        .o_hex_wren   (hex_wren      ),
        .o_timer_wren (timer_wren    ),
        .o_gpio_wren  (gpio_wren     ),
        .o_tb_wren    (tb_wren       ),
        .o_dmem_rden  (dmem_rden     ),
        .o_led_rden   (led_rden      ),
        .o_hex_rden   (hex_rden      ),
        .o_sw_rden    (sw_rden       ),
        .o_key_rden   (key_rden      ),
        .o_timer_rden (timer_rden    ),
        .o_gpio_rden  (gpio_rden     ),
        .i_dmem_rdata (dmem_rdata    ),
        .i_led_rdata  (led_rdata     ),
        .i_hex_rdata  (hex_rdata     ),
        .i_sw_rdata   (sw_rdata      ),
        .i_key_rdata  (key_rdata     ),
        .i_timer_rdata(timer_rdata   ),
        .i_gpio_rdata (gpio_rdata    )
    );

    dmem #(
        .ADDR_WIDTH (`DMEM_ADDR_WIDTH)
    ) u_dmem (
        .i_clk   (i_clk     ),
        .i_addr  (dev_addr  ),
        .i_wdata (dev_wdata ),
        .i_bmsk  (dev_bmsk  ),
        .i_wren  (dmem_wren ),
        .i_rden  (dmem_rden ),
        .o_rdata (dmem_rdata)
    );

    led u_led (
        .i_clk   (i_clk     ),
        .i_rstn  (i_rstn    ),
        .i_addr  (dev_offset),
        .i_wdata (dev_wdata ),
        .i_bmsk  (dev_bmsk  ),
        .i_wren  (led_wren  ),
        .i_rden  (led_rden  ),
        .o_rdata (led_rdata ),
        .o_ledr  (o_ledr    ),
        .o_ledg  (o_ledg    ),
        .o_ledb  (o_ledb    )
    );

    hex_display u_hex (
        .i_clk   (i_clk     ),
        .i_rstn  (i_rstn    ),
        .i_addr  (dev_offset),
        .i_wdata (dev_wdata ),
        .i_bmsk  (dev_bmsk  ),
        .i_wren  (hex_wren  ),
        .i_rden  (hex_rden  ),
        .o_rdata (hex_rdata ),
        .o_hex0  (o_hex0    ),
        .o_hex1  (o_hex1    ),
        .o_hex2  (o_hex2    ),
        .o_hex3  (o_hex3    ),
        .o_hex4  (o_hex4    ),
        .o_hex5  (o_hex5    ),
        .o_hex6  (o_hex6    ),
        .o_hex7  (o_hex7    )
    );

    sw_btn u_sw_btn (
        .i_clk       (i_clk     ),
        .i_rstn      (i_rstn    ),
        .i_addr      (dev_offset),
        .i_sw        (i_sw      ),
        .i_key       (i_key     ),
        .i_sw_rden   (sw_rden   ),
        .i_key_rden  (key_rden  ),
        .o_sw_rdata  (sw_rdata  ),
        .o_key_rdata (key_rdata )
    );

    timer u_timer (
        .i_clk   (i_clk      ),
        .i_rstn  (i_rstn     ),
        .i_addr  (dev_offset ),
        .i_wdata (dev_wdata  ),
        .i_bmsk  (dev_bmsk   ),
        .i_wren  (timer_wren ),
        .i_rden  (timer_rden ),
        .o_rdata (timer_rdata)
    );

    gpio_ctrl u_gpio (
        .i_clk      (i_clk     ),
        .i_rstn     (i_rstn    ),
        .i_addr     (dev_offset),
        .i_wdata    (dev_wdata ),
        .i_bmsk     (dev_bmsk  ),
        .i_wren     (gpio_wren ),
        .i_rden     (gpio_rden ),
        .o_rdata    (gpio_rdata),
        .i_gpio_in  (i_gpio_in ),
        .o_gpio_out (o_gpio_out),
        .o_gpio_dir (o_gpio_dir)
    );

    // Testbench device: outputs are combinational (not registered)
    tb_device u_tb_device (
        .i_addr        (dev_offset   ),
        .i_wdata       (dev_wdata    ),
        .i_wren        (tb_wren      ),
        .o_event_valid (o_event_valid),
        .o_event_data  (o_event_data ),
        .o_print_valid (o_print_valid),
        .o_print_char  (o_print_char ),
        .o_halt        (o_halt       )
    );

endmodule

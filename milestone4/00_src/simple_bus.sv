// ============================================================================
// simple_bus (Milestone 4): one master (the core, from its MEM stage), fixed
// one-cycle read latency.
//   Cycle t   : the core drives addr / wdata / bmsk / wren / rden.
//               The selected device writes, or samples the read address,
//               at the rising edge that ends cycle t.
//   Cycle t+1 : the selected device returns its read data. The select signals
//               of cycle t are registered (sel_q) so the read mux picks the
//               device that was addressed one cycle earlier.
// sel_q only changes on a read, so the returned value is held while rden = 0.
// Unmapped addresses and the testbench device read 0.
// ============================================================================
module simple_bus (
    input  logic        i_clk        ,
    input  logic        i_rstn       ,
    // core side
    input  logic [31:0] i_core_addr  ,
    input  logic [31:0] i_core_wdata ,
    input  logic [ 3:0] i_core_bmsk  ,
    input  logic        i_core_wren  ,
    input  logic        i_core_rden  ,
    output logic [31:0] o_core_rdata ,
    // shared signals to every device
    output logic [31:0] o_dev_addr   ,
    output logic [11:0] o_dev_offset ,
    output logic [31:0] o_dev_wdata  ,
    output logic [ 3:0] o_dev_bmsk   ,
    // write enables
    output logic        o_dmem_wren  ,
    output logic        o_led_wren   ,
    output logic        o_hex_wren   ,
    output logic        o_timer_wren ,
    output logic        o_gpio_wren  ,
    output logic        o_tb_wren    ,
    // read enables
    output logic        o_dmem_rden  ,
    output logic        o_led_rden   ,
    output logic        o_hex_rden   ,
    output logic        o_sw_rden    ,
    output logic        o_key_rden   ,
    output logic        o_timer_rden ,
    output logic        o_gpio_rden  ,
    // read data (valid one cycle after the read)
    input  logic [31:0] i_dmem_rdata ,
    input  logic [31:0] i_led_rdata  ,
    input  logic [31:0] i_hex_rdata  ,
    input  logic [31:0] i_sw_rdata   ,
    input  logic [31:0] i_key_rdata  ,
    input  logic [31:0] i_timer_rdata,
    input  logic [31:0] i_gpio_rdata
);

    logic       io_page;
    logic       sel_dmem, sel_led, sel_hex, sel_sw, sel_key, sel_timer, sel_gpio, sel_tb;
    logic [6:0] sel_q;   // {gpio, timer, key, sw, hex, led, dmem} of the last read

    // ---------------- address decoder ----------------
    assign sel_dmem  = (i_core_addr[31:14] == 18'h2_1000);
    assign io_page   = (i_core_addr[31:16] == 16'h4000);
    assign sel_led   = io_page & (i_core_addr[15:12] == 4'h0);
    assign sel_hex   = io_page & (i_core_addr[15:12] == 4'h1);
    assign sel_sw    = io_page & (i_core_addr[15:12] == 4'h2);
    assign sel_key   = io_page & (i_core_addr[15:12] == 4'h3);
    assign sel_timer = io_page & (i_core_addr[15:12] == 4'h4);
    assign sel_gpio  = io_page & (i_core_addr[15:12] == 4'h5);
    assign sel_tb    = io_page & (i_core_addr[15:12] == 4'hF);

    // ---------------- shared signals ----------------
    assign o_dev_addr   = i_core_addr;
    assign o_dev_offset = i_core_addr[11:0];
    assign o_dev_wdata  = i_core_wdata;
    assign o_dev_bmsk   = i_core_bmsk;

    // ---------------- write enables ----------------
    assign o_dmem_wren  = i_core_wren & sel_dmem;
    assign o_led_wren   = i_core_wren & sel_led;
    assign o_hex_wren   = i_core_wren & sel_hex;
    assign o_timer_wren = i_core_wren & sel_timer;
    assign o_gpio_wren  = i_core_wren & sel_gpio;
    assign o_tb_wren    = i_core_wren & sel_tb;

    // ---------------- read enables ----------------
    assign o_dmem_rden  = i_core_rden & sel_dmem;
    assign o_led_rden   = i_core_rden & sel_led;
    assign o_hex_rden   = i_core_rden & sel_hex;
    assign o_sw_rden    = i_core_rden & sel_sw;
    assign o_key_rden   = i_core_rden & sel_key;
    assign o_timer_rden = i_core_rden & sel_timer;
    assign o_gpio_rden  = i_core_rden & sel_gpio;

    // ---------------- registered select for the read data ----------------
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn)          sel_q <= 7'b0;
        else if (i_core_rden) sel_q <= {sel_gpio, sel_timer, sel_key, sel_sw, sel_hex, sel_led, sel_dmem};
    end

    assign o_core_rdata = ({32{sel_q[0]}} & i_dmem_rdata )
                        | ({32{sel_q[1]}} & i_led_rdata  )
                        | ({32{sel_q[2]}} & i_hex_rdata  )
                        | ({32{sel_q[3]}} & i_sw_rdata   )
                        | ({32{sel_q[4]}} & i_key_rdata  )
                        | ({32{sel_q[5]}} & i_timer_rdata)
                        | ({32{sel_q[6]}} & i_gpio_rdata );

endmodule

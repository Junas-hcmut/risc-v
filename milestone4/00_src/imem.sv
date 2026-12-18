// Instruction memory, synchronous read: the address is sampled at the rising
// edge when i_rden = 1 and the instruction is valid in the next cycle.
// While i_rden = 0 the last instruction is held (used during a stall).
// IMEM_4B: one 32-bit word per line (word array, maps to FPGA block memory).
// Default : one byte per line (byte array, simulation).
module imem #(
    parameter logic [31:0] START_ADDR  = 32'h8000_0000,
    parameter int          ADDR_WIDTH  = 16,
    parameter              PROGRAMFILE = ""
) (
    input  logic        i_clk  ,
    input  logic        i_rden ,
    input  logic [31:0] i_addr ,
    output logic [31:0] o_data
);

    logic [ADDR_WIDTH-1:2] word_addr;
    logic [31:0]           word_data, data_q;
    logic                  in_range, in_range_q;

`ifdef IMEM_4B
    logic [31:0] mem [2**(ADDR_WIDTH-2)];
    initial $readmemh(PROGRAMFILE, mem);
    assign word_data = mem[word_addr];
`else
    logic [7:0]  mem [2**ADDR_WIDTH];
    initial $readmemh(PROGRAMFILE, mem);
    assign word_data = {mem[{word_addr, 2'b11}], mem[{word_addr, 2'b10}],
                        mem[{word_addr, 2'b01}], mem[{word_addr, 2'b00}]};
`endif

    assign word_addr = i_addr[ADDR_WIDTH-1:2];
    assign in_range  = (i_addr[31:ADDR_WIDTH] == START_ADDR[31:ADDR_WIDTH]);

    // The read itself is a plain registered read (block-memory friendly);
    // the out-of-range check is registered beside it and applied after.
    always_ff @(posedge i_clk) begin
        if (i_rden) begin
            data_q     <= word_data;
            in_range_q <= in_range;
        end
    end

    assign o_data = in_range_q ? data_q : 32'h0000_0000;

endmodule

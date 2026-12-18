// Data memory, synchronous read and write (FPGA block memory with byte enables).
// Write: at the rising edge when i_wren = 1, only the bytes with i_bmsk = 1.
// Read : address sampled at the rising edge when i_rden = 1, data valid in the
//        next cycle and held while i_rden = 0.
module dmem #(
    parameter int ADDR_WIDTH = 14
) (
    input  logic        i_clk  ,
    input  logic [31:0] i_addr ,
    input  logic [31:0] i_wdata,
    input  logic [ 3:0] i_bmsk ,
    input  logic        i_wren ,
    input  logic        i_rden ,
    output logic [31:0] o_rdata
);

    logic [3:0][7:0]       mem [2**(ADDR_WIDTH-2)];
    logic [ADDR_WIDTH-1:2] word_addr;

    assign word_addr = i_addr[ADDR_WIDTH-1:2];

    // synthesis translate_off
    initial mem = '{default: '0};
    // synthesis translate_on

    always_ff @(posedge i_clk) begin
        if (i_wren) begin
            if (i_bmsk[0]) mem[word_addr][0] <= i_wdata[ 7: 0];
            if (i_bmsk[1]) mem[word_addr][1] <= i_wdata[15: 8];
            if (i_bmsk[2]) mem[word_addr][2] <= i_wdata[23:16];
            if (i_bmsk[3]) mem[word_addr][3] <= i_wdata[31:24];
        end
        if (i_rden) o_rdata <= mem[word_addr];
    end

endmodule

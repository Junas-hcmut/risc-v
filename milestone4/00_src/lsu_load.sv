// Load half of the LSU (WB stage): the read data arrives one cycle after the
// request, so the low address bits and the load type are carried from MEM to
// WB, and the byte / halfword is selected and extended here.
module lsu_load (
    input  logic [1:0]  i_offset,
    input  logic [2:0]  i_type,
    input  logic [31:0] i_dmem_rdata,
    output logic [31:0] o_ld_data
);
    localparam logic [2:0] T_B  = 3'b000;
    localparam logic [2:0] T_H  = 3'b001;
    localparam logic [2:0] T_W  = 3'b010;
    localparam logic [2:0] T_BU = 3'b100;
    localparam logic [2:0] T_HU = 3'b101;

    logic [1:0]  offset;
    logic [7:0]  ld_byte;
    logic [15:0] ld_half;

    assign offset = i_offset;

    always_comb begin
        case (offset)
            2'b00: ld_byte = i_dmem_rdata[ 7: 0];
            2'b01: ld_byte = i_dmem_rdata[15: 8];
            2'b10: ld_byte = i_dmem_rdata[23:16];
            2'b11: ld_byte = i_dmem_rdata[31:24];
        endcase
        case (offset)
            2'b00: ld_half = i_dmem_rdata[15: 0];
            2'b01: ld_half = i_dmem_rdata[23: 8];
            2'b10: ld_half = i_dmem_rdata[31:16];
            2'b11: ld_half = {8'b0, i_dmem_rdata[31:24]};   // vat sang word sau
        endcase
    end

    always_comb begin
        case (i_type)
            T_B:     o_ld_data = {{24{ld_byte[7]}},  ld_byte};
            T_BU:    o_ld_data = {24'b0,             ld_byte};
            T_H:     o_ld_data = {{16{ld_half[15]}}, ld_half};
            T_HU:    o_ld_data = {16'b0,             ld_half};
            T_W:     begin
                case (offset)
                    2'b00: o_ld_data = i_dmem_rdata;
                    2'b01: o_ld_data = {8'b0,  i_dmem_rdata[31:8]};
                    2'b10: o_ld_data = {16'b0, i_dmem_rdata[31:16]};
                    2'b11: o_ld_data = {24'b0, i_dmem_rdata[31:24]};
                endcase
            end
            default: o_ld_data = i_dmem_rdata;
        endcase
    end

endmodule

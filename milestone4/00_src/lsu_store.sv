// Store half of the LSU (MEM stage): align the store data to its byte lane
// and build the byte mask. Same alignment rules as the Milestone 2 LSU.
module lsu_store (
    input  logic [31:0] i_addr,
    input  logic [31:0] i_st_data,
    input  logic [2:0]  i_type,
    output logic [31:0] o_wdata,
    output logic [ 3:0] o_bmsk
);
    logic [1:0]  offset;
    logic [31:0] o_dmem_wdata;
    logic [ 3:0] o_dmem_bmsk;

    assign offset  = i_addr[1:0];
    assign o_wdata = o_dmem_wdata;
    assign o_bmsk  = o_dmem_bmsk;

    always_comb begin
        case (i_type[1:0])
            2'b00: begin                                    // byte
                o_dmem_wdata = {4{i_st_data[7:0]}};
                case (offset)
                    2'b00: o_dmem_bmsk = 4'b0001;
                    2'b01: o_dmem_bmsk = 4'b0010;
                    2'b10: o_dmem_bmsk = 4'b0100;
                    2'b11: o_dmem_bmsk = 4'b1000;
                endcase
            end
            2'b01: begin                                    // halfword
                case (offset)
                    2'b00: begin
                        o_dmem_wdata = {2{i_st_data[15:0]}};
                        o_dmem_bmsk  = 4'b0011;
                    end
                    2'b01: begin
                        o_dmem_wdata = {8'b0, i_st_data[15:0], 8'b0};
                        o_dmem_bmsk  = 4'b0110;
                    end
                    2'b10: begin
                        o_dmem_wdata = {2{i_st_data[15:0]}};
                        o_dmem_bmsk  = 4'b1100;
                    end
                    2'b11: begin                            // vat sang word sau
                        o_dmem_wdata = {i_st_data[7:0], 24'b0};
                        o_dmem_bmsk  = 4'b1000;
                    end
                endcase
            end
            default: begin                                  // word
                case (offset)
                    2'b00: begin
                        o_dmem_wdata = i_st_data;
                        o_dmem_bmsk  = 4'b1111;
                    end
                    2'b01: begin
                        o_dmem_wdata = {i_st_data[23:0], 8'b0};
                        o_dmem_bmsk  = 4'b1110;
                    end
                    2'b10: begin
                        o_dmem_wdata = {i_st_data[15:0], 16'b0};
                        o_dmem_bmsk  = 4'b1100;
                    end
                    2'b11: begin
                        o_dmem_wdata = {i_st_data[7:0], 24'b0};
                        o_dmem_bmsk  = 4'b1000;
                    end
                endcase
            end
        endcase
    end

    // ------------------------------------------------------------------
    // Load: chon byte/halfword theo offset, roi sign- hoac zero-extend
    // ------------------------------------------------------------------
endmodule

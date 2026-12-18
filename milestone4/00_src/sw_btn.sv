// ============================================================================
// sw_btn: hai device chi doc (Table 6), moi device co 1 thanh ghi o offset +0x0.
//   SW  (slot 0x4000_2xxx): bit = 1 khi switch bat.
//   KEY (slot 0x4000_3xxx): bit = 1 khi nut dang duoc nhan.
// Chan nut nhan active low (0 khi nhan) nen thanh ghi KEY = dao cua chan.
// Moi ngo vao qua bo dong bo 2 flip-flop (Figure 6) vi switch/nut doi trang thai
// bat dong bo voi clock. Ghi vao hai device nay bi bo qua (bus khong cap wren).
// ============================================================================
module sw_btn (
    input  logic        i_clk      ,
    input  logic        i_rstn     ,
    input  logic [11:0] i_addr     ,
    input  logic [17:0] i_sw       ,
    input  logic [ 3:0] i_key      ,     // active low
    input  logic        i_sw_rden  ,
    input  logic        i_key_rden ,
    output logic [31:0] o_sw_rdata ,
    output logic [31:0] o_key_rdata
);

    logic [31:0] sw_rdata_c, key_rdata_c;

    logic [17:0] sw_meta , sw_q ;
    logic [ 3:0] key_meta, key_q;
    logic        sel_reg;

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            sw_meta  <= '0;
            sw_q     <= '0;
            key_meta <= '0;
            key_q    <= '0;
        end else begin
            sw_meta  <= i_sw;
            sw_q     <= sw_meta;
            key_meta <= ~i_key;          // doi sang muc tich cuc cao: 1 = dang nhan
            key_q    <= key_meta;
        end
    end

    assign sel_reg     = (i_addr[11:2] == 10'h000);   // chi co offset +0x0
    assign sw_rdata_c  = sel_reg ? {14'b0, sw_q } : 32'h0;
    assign key_rdata_c = sel_reg ? {28'b0, key_q} : 32'h0;


    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            o_sw_rdata  <= 32'h0;
            o_key_rdata <= 32'h0;
        end else begin
            if (i_sw_rden ) o_sw_rdata  <= sw_rdata_c;
            if (i_key_rden) o_key_rdata <= key_rdata_c;
        end
    end

endmodule

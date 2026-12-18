// ============================================================================
// predictor: BTB + BHT/PHT, looked up with next_pc (synchronous read, like
// IMEM) so the prediction for an instruction is ready when it is in IF.
//   USE_BTB = 0          : no prediction, fetch always continues at PC + 4.
//   USE_BTB = 1, BHT = 0 : static taken: predict taken on every BTB hit.
//   USE_BHT = 1          : bimodal: taken = hit & (jal | counter[1]),
//                          BHT indexed by PC[M+1:2].
//   GSHARE  = 1          : PHT indexed by PC[M+1:2] XOR GHR (M history bits).
// BTB: 2^N entries {valid, tag = PC[31:N+2], target, jal}. BHT/PHT: 2^M
// 2-bit counters, reset to weakly not taken (01). The GHR is updated with the
// outcome of each resolved conditional branch.
// ============================================================================
module predictor #(
    parameter int N       = 6,     // BTB index bits  -> 2^N entries
    parameter int M       = 8,     // BHT index bits  -> 2^M counters, M history bits
    parameter bit USE_BTB = 1'b1,
    parameter bit USE_BHT = 1'b1,
    parameter bit GSHARE  = 1'b1
) (
    input  logic          i_clk       ,
    input  logic          i_rstn      ,
    // lookup (IF)
    input  logic          i_rden      ,   // = IMEM read enable
    input  logic [31:0]   i_next_pc   ,   // address being fetched next
    input  logic [31:0]   i_pc        ,   // PC now in IF (tag compare)
    output logic          o_hit       ,
    output logic          o_taken     ,
    output logic [31:0]   o_target    ,
    output logic [1:0]    o_count     ,
    output logic [M-1:0]  o_index     ,
    // update (EX)
    input  logic          i_upd_valid ,   // resolved branch or jal
    input  logic          i_upd_cond  ,   // resolved conditional branch
    input  logic          i_upd_jal   ,
    input  logic          i_upd_taken ,
    input  logic [31:0]   i_upd_pc    ,
    input  logic [31:0]   i_upd_target,
    input  logic [M-1:0]  i_upd_index ,
    input  logic [1:0]    i_upd_count
);

    localparam int TW = 30 - N;    // tag width = PC[31:N+2]

    // ---------------- BTB ----------------
    logic [2**N-1:0] btb_valid;
    logic [TW-1:0]   btb_tag [2**N];
    logic [31:0]     btb_tgt [2**N];
    logic            btb_jal [2**N];
    logic            valid_q, jal_q;
    logic [TW-1:0]   tag_q;
    logic [N-1:0]    rd_btb_idx, wr_btb_idx;

    assign rd_btb_idx = i_next_pc[N+1:2];
    assign wr_btb_idx = i_upd_pc [N+1:2];

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn)                       btb_valid <= '0;
        else if (USE_BTB & i_upd_valid)    btb_valid[wr_btb_idx] <= 1'b1;
    end

    always_ff @(posedge i_clk) begin
        if (USE_BTB & i_upd_valid) begin
            btb_tag[wr_btb_idx] <= i_upd_pc[31:N+2];
            btb_tgt[wr_btb_idx] <= i_upd_target;
            btb_jal[wr_btb_idx] <= i_upd_jal;
        end
    end

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn)     valid_q <= 1'b0;
        else if (i_rden) valid_q <= btb_valid[rd_btb_idx];
    end

    always_ff @(posedge i_clk) begin
        if (i_rden) begin
            tag_q    <= btb_tag[rd_btb_idx];
            o_target <= btb_tgt[rd_btb_idx];
            jal_q    <= btb_jal[rd_btb_idx];
        end
    end

    assign o_hit = USE_BTB & valid_q & (tag_q == i_pc[31:N+2]);

    // ---------------- BHT / PHT and GHR ----------------
    logic [2**M-1:0][1:0] bht;
    logic [M-1:0]         ghr;
    logic [M-1:0]         rd_bht_idx;

    assign rd_bht_idx = GSHARE ? (i_next_pc[M+1:2] ^ ghr) : i_next_pc[M+1:2];

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            bht <= {(2**M){2'b01}};
            ghr <= '0;
        end else begin
            if (USE_BHT & i_upd_cond) bht[i_upd_index] <= i_upd_count;
            if (GSHARE  & i_upd_cond) ghr <= {ghr[M-2:0], i_upd_taken};
        end
    end

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            o_count <= 2'b01;
            o_index <= '0;
        end else if (i_rden) begin
            o_count <= bht[rd_bht_idx];
            o_index <= rd_bht_idx;
        end
    end

    // static taken without BHT; jal is always taken once it is in the BTB
    assign o_taken = o_hit & (~USE_BHT | jal_q | o_count[1]);

endmodule

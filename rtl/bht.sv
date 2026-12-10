// verilator lint_off UNUSEDSIGNAL
module bht #(
  parameter int AW = 6
) (
  input  logic        clk,
  input  logic [31:0] rd_pc,
  output logic        pred_taken,
  input  logic        upd_en,
  input  logic [31:0] upd_pc,
  input  logic        upd_taken
);
  logic [1:0] t [2**AW];

  initial for (int i = 0; i < 2**AW; i++) t[i] = 2'b01;   // weakly not taken

  wire [AW-1:0] ri = rd_pc[AW+1:2];
  wire [AW-1:0] ui = upd_pc[AW+1:2];

  assign pred_taken = t[ri][1];

  always_ff @(posedge clk)
    if (upd_en) begin
      if (upd_taken  && t[ui] != 2'b11) t[ui] <= t[ui] + 2'b01;
      if (!upd_taken && t[ui] != 2'b00) t[ui] <= t[ui] - 2'b01;
    end
endmodule

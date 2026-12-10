module baud_gen #(
  parameter int CLK_HZ = 100_000_000,
  parameter int BAUD   = 115_200
) (
  input  logic clk,
  input  logic rst,
  output logic tick16   // one pulse per 1/16 bit time
);
  localparam int DIV = (CLK_HZ + (BAUD*8)) / (BAUD*16);   // rounded
  localparam int CW  = (DIV > 1) ? $clog2(DIV) : 1;

  logic [CW-1:0] cnt;

  always_ff @(posedge clk) begin
    if (rst || cnt == CW'(DIV-1)) cnt <= '0;
    else                          cnt <= cnt + 1'b1;
  end

  assign tick16 = (cnt == CW'(DIV-1));
endmodule

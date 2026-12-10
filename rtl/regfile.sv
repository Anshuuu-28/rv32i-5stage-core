module regfile (
  input  logic        clk,
  input  logic        we,
  input  logic [4:0]  ra1, ra2, wa,
  input  logic [31:0] wd,
  output logic [31:0] rd1, rd2
);
  logic [31:0] r [32];

  // write-through: a value being written this cycle is visible to the read ports
  assign rd1 = (ra1 == 5'd0) ? 32'b0 : (we && wa == ra1) ? wd : r[ra1];
  assign rd2 = (ra2 == 5'd0) ? 32'b0 : (we && wa == ra2) ? wd : r[ra2];

  always_ff @(posedge clk)
    if (we && wa != 5'd0) r[wa] <= wd;
endmodule

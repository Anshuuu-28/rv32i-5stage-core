module rv_alu (
  input  logic [31:0] a,
  input  logic [31:0] b,
  input  logic [3:0]  op,
  output logic [31:0] y
);
  `include "rv_defs.svh"

  always_comb begin
    case (op)
      A_ADD:   y = a + b;
      A_SUB:   y = a - b;
      A_SLL:   y = a << b[4:0];
      A_SLT:   y = {31'b0, $signed(a) < $signed(b)};
      A_SLTU:  y = {31'b0, a < b};
      A_XOR:   y = a ^ b;
      A_SRL:   y = a >> b[4:0];
      A_SRA:   y = 32'($signed(a) >>> b[4:0]);
      A_OR:    y = a | b;
      A_AND:   y = a & b;
      default: y = 32'b0;
    endcase
  end
endmodule

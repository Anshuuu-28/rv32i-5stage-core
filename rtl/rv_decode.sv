// verilator lint_off UNUSEDSIGNAL
module rv_decode (
  input  logic [31:0] instr,
  output logic        is_lui, is_auipc, is_jal, is_jalr, is_branch, is_load, is_store,
  output logic        alu_src_imm,
  output logic        reg_write,
  output logic        uses_rs1, uses_rs2,
  output logic [3:0]  alu_op
);
  `include "rv_defs.svh"

  wire [6:0] opcode = instr[6:0];
  wire [2:0] f3     = instr[14:12];
  wire       f7b5   = instr[30];

  logic [3:0] alu_fn;

  always_comb begin
    case (f3)
      3'b000:  alu_fn = (opcode == OP_REG && f7b5) ? A_SUB : A_ADD;
      3'b001:  alu_fn = A_SLL;
      3'b010:  alu_fn = A_SLT;
      3'b011:  alu_fn = A_SLTU;
      3'b100:  alu_fn = A_XOR;
      3'b101:  alu_fn = f7b5 ? A_SRA : A_SRL;
      3'b110:  alu_fn = A_OR;
      default: alu_fn = A_AND;
    endcase

    is_lui    = (opcode == OP_LUI);
    is_auipc  = (opcode == OP_AUIPC);
    is_jal    = (opcode == OP_JAL);
    is_jalr   = (opcode == OP_JALR);
    is_branch = (opcode == OP_BRANCH);
    is_load   = (opcode == OP_LOAD);
    is_store  = (opcode == OP_STORE);

    alu_src_imm = (opcode != OP_REG) && (opcode != OP_BRANCH);
    reg_write   = is_lui || is_auipc || is_jal || is_jalr || is_load || (opcode == OP_IMM) || (opcode == OP_REG);
    uses_rs1    = is_jalr || is_branch || is_load || is_store || (opcode == OP_IMM) || (opcode == OP_REG);
    uses_rs2    = is_branch || is_store || (opcode == OP_REG);
    alu_op      = (opcode == OP_IMM || opcode == OP_REG) ? alu_fn : A_ADD;
  end
endmodule

  li s0, 0x10000000
  addi x0, x0, 5
  add x1, x0, x0
  bnez x1, fail
  li x2, 123
  sw x2, 0(s0)
  lw x0, 0(s0)
  add x3, x0, x0
  bnez x3, fail
  lui x0, 0x12345
  or x4, x0, x0
  bnez x4, fail
  jal x0, nxt
  j fail
nxt:
  add x5, x0, x2
  li x6, 123
  bne x5, x6, fail
  j pass

  lui x1, 0xABCDE
  li x2, 0xABCDE000
  bne x1, x2, fail
  auipc x3, 0
  auipc x4, 1
  sub x5, x4, x3
  li x6, 0x1004
  bne x5, x6, fail
  lui x7, 0
  bnez x7, fail
  lui x8, 0xFFFFF
  li x9, 0xFFFFF000
  bne x8, x9, fail
  j pass

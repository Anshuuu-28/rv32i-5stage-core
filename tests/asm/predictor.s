  li x1, 100
  li x2, 0
  li x3, 0
lp:
  andi x4, x1, 1
  beqz x4, even
  addi x2, x2, 1
  j nxt
even:
  addi x3, x3, 1
nxt:
  addi x1, x1, -1
  bnez x1, lp
  li x5, 50
  bne x2, x5, fail
  bne x3, x5, fail
  j pass

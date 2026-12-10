  li x1, -1
  li x2, 1
  beq x1, x1, b1
  j fail
b1:
  beq x1, x2, fail
  bne x1, x2, b2
  j fail
b2:
  bne x1, x1, fail
  blt x1, x2, b3
  j fail
b3:
  blt x2, x1, fail
  blt x1, x1, fail
  bge x2, x1, b4
  j fail
b4:
  bge x1, x2, fail
  bge x1, x1, b5
  j fail
b5:
  bltu x2, x1, b6
  j fail
b6:
  bltu x1, x2, fail
  bgeu x1, x2, b7
  j fail
b7:
  bgeu x2, x1, fail
  bgeu x2, x2, b8
  j fail
b8:
  li x3, 0
  li x4, 50
lp:
  add x3, x3, x4
  addi x4, x4, -1
  bnez x4, lp
  li x5, 1275
  bne x3, x5, fail
  li x6, 0
  li x7, 10
outer:
  li x9, 10
inner:
  addi x6, x6, 1
  addi x9, x9, -1
  bnez x9, inner
  addi x7, x7, -1
  bnez x7, outer
  li x10, 100
  bne x6, x10, fail
  j pass

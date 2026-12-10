  li s0, 0x10000000
  li x1, 0x11
  sw x0, 0(s0)
  li x2, 0
  beq x0, x0, t1
  sw x1, 0(s0)
  li x2, 99
  addi x2, x2, 1
t1:
  lw x3, 0(s0)
  bnez x3, fail
  bnez x2, fail
  jal x4, t2
  sw x1, 0(s0)
  li x2, 77
t2:
  lw x3, 0(s0)
  bnez x3, fail
  bnez x2, fail
  li x5, t3
  jalr x6, 0(x5)
  sw x1, 0(s0)
  li x2, 55
t3:
  lw x3, 0(s0)
  bnez x3, fail
  bnez x2, fail
  li x7, 6
  li x18, 0
tr:
  addi x18, x18, 1
  addi x7, x7, -1
  bnez x7, tr
  sw x1, 0(s0)
  lw x3, 0(s0)
  bne x3, x1, fail
  li x9, 6
  bne x18, x9, fail
  j pass

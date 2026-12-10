  li s0, 0x10000000
  li x1, 100
  sw x1, 0(s0)
  li x1, 5
  sw x1, 4(s0)
  lw x2, 0(s0)
  addi x3, x2, 1
  li x4, 101
  bne x3, x4, fail
  lw x5, 4(s0)
  sub x6, x3, x5
  li x7, 96
  bne x6, x7, fail
  lw x9, 0(s0)
  sw x9, 8(s0)
  lw x10, 8(s0)
  li x11, 100
  bne x10, x11, fail
  li x12, 0x10000020
  sw x12, 16(s0)
  li x13, 1234
  sw x13, 0(x12)
  lw x14, 16(s0)
  lw x15, 0(x14)
  li x16, 1234
  bne x15, x16, fail
  lw x17, 0(s0)
  li x18, 100
  beq x17, x18, lb_ok
  j fail
lb_ok:
  lw x19, 0(s0)
  bne x19, x18, fail
  auipc x20, 0
  addi x20, x20, 24
  sw x20, 24(s0)
  lw x21, 24(s0)
  jalr x0, 0(x21)
  j fail
  lw x22, 0(s0)
  nop
  addi x23, x22, 1
  li x24, 101
  bne x23, x24, fail
  lw x25, 0(s0)
  lw x25, 4(s0)
  addi x26, x25, 0
  li x27, 5
  bne x26, x27, fail
  j pass

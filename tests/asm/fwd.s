  li s0, 0x10000000
  li x1, 1
  add x1, x1, x1
  add x1, x1, x1
  add x1, x1, x1
  add x1, x1, x1
  add x1, x1, x1
  add x1, x1, x1
  add x1, x1, x1
  add x1, x1, x1
  add x1, x1, x1
  add x1, x1, x1
  li x2, 1024
  bne x1, x2, fail
  li x10, 10
  li x11, 20
  add x12, x10, x11
  add x13, x12, x12
  sub x14, x13, x12
  li x15, 30
  bne x14, x15, fail
  li x15, 60
  bne x13, x15, fail
  li x16, 7
  nop
  add x17, x16, x16
  li x18, 14
  bne x17, x18, fail
  li x19, 5
  nop
  nop
  addi x20, x19, 1
  li x21, 6
  bne x20, x21, fail
  li x22, 1
  li x22, 2
  add x23, x22, x0
  li x24, 2
  bne x23, x24, fail
  li x25, 77
  addi x25, x25, 1
  sw x25, 0(s0)
  lw x26, 0(s0)
  li x27, 78
  bne x26, x27, fail
  addi x28, x0, 3
  addi x29, x0, 3
  beq x28, x29, ok1
  j fail
ok1:
  j pass

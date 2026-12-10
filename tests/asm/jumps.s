  auipc x1, 0
  jal x2, j1
  j fail
j1:
  addi x3, x1, 8
  bne x2, x3, fail
  auipc x4, 0
  addi x4, x4, 13
  jalr x5, 0(x4)
  andi x6, x4, -2
  bne x5, x6, fail
  jal ra, func
  li x10, 1
  j after
func:
  addi x11, x0, 42
  ret
after:
  li x12, 42
  bne x11, x12, fail
  li x13, 1
  bne x10, x13, fail
  auipc x14, 0
  addi x14, x14, 16
  jalr x0, 0(x14)
  j fail
  j jb_start
jb_target:
  li x15, 9
  j jb_done
jb_start:
  jal x0, jb_target
jb_done:
  li x16, 9
  bne x15, x16, fail
  j pass

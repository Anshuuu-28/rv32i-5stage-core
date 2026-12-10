  li s0, 0x10000000
  li t0, 0
  li t1, 1
  li t2, 2
  li t3, 31
  sw t0, 0(s0)
  sw t1, 4(s0)
fl:
  add t4, t0, t1
  slli t5, t2, 2
  add t5, t5, s0
  sw t4, 0(t5)
  mv t0, t1
  mv t1, t4
  addi t2, t2, 1
  blt t2, t3, fl
  lw a0, 120(s0)
  li a1, 832040
  bne a0, a1, fail
  j pass

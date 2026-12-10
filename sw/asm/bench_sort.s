  li s0, 0x10000000
  li t0, 12345
  li t1, 0
  li t2, 48
fill:
  slli t3, t0, 2
  add t0, t0, t3
  addi t0, t0, 3
  andi t0, t0, 0x7FF
  slli t4, t1, 2
  add t4, t4, s0
  sw t0, 0(t4)
  addi t1, t1, 1
  blt t1, t2, fill
  li t1, 0
outer:
  li t3, 0
  sub t5, t2, t1
  addi t5, t5, -1
inner:
  slli t4, t3, 2
  add t4, t4, s0
  lw a0, 0(t4)
  lw a1, 4(t4)
  ble a0, a1, noswap
  sw a1, 0(t4)
  sw a0, 4(t4)
noswap:
  addi t3, t3, 1
  blt t3, t5, inner
  addi t1, t1, 1
  addi a2, t2, -1
  blt t1, a2, outer
  li t1, 1
verify:
  slli t4, t1, 2
  add t4, t4, s0
  lw a0, -4(t4)
  lw a1, 0(t4)
  bgt a0, a1, fail
  addi t1, t1, 1
  blt t1, t2, verify
  j pass

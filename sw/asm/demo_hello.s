# EXPECT_UART: Hello, RV32I!
  li s0, 0x20000000
  li s1, msg
loop:
  lbu a0, 0(s1)
  beqz a0, done
wait:
  lw t0, 4(s0)
  andi t0, t0, 1
  beqz t0, wait
  sw a0, 0(s0)
  addi s1, s1, 1
  j loop
done:
  lw t1, 16(s0)
  sw t1, 12(s0)
  li t2, 0x2000001C
  sw zero, 0(t2)
  j .
.data
msg:
  .asciz "Hello, RV32I!\n"

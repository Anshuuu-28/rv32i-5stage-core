# EXPECT_UART: Hello
# RX_HEX: 48656c6c6f
  li s0, 0x20000000
  li s2, 5
echo:
w1:
  lw t0, 4(s0)
  andi t0, t0, 2
  beqz t0, w1
  lw a0, 8(s0)
w2:
  lw t0, 4(s0)
  andi t0, t0, 1
  beqz t0, w2
  sw a0, 0(s0)
  addi s2, s2, -1
  bnez s2, echo
  li t2, 0x2000001C
  sw zero, 0(t2)
  j .

# EXPECT_UART: RV32I core ready\r\nQ
# RX_HEX: 51
# TIMEOUT_OK: 30000
  li s0, 0x20000000
  li s1, msg
print:
  lbu a0, 0(s1)
  beqz a0, main
wt:
  lw t0, 4(s0)
  andi t0, t0, 1
  beqz t0, wt
  sw a0, 0(s0)
  addi s1, s1, 1
  j print
main:
  lw t1, 16(s0)
  sw t1, 12(s0)
  lw t0, 4(s0)
  andi t0, t0, 2
  beqz t0, main
  lw a0, 8(s0)
wr:
  lw t0, 4(s0)
  andi t0, t0, 1
  beqz t0, wr
  sw a0, 0(s0)
  j main
.data
msg:
  .asciz "RV32I core ready\r\n"

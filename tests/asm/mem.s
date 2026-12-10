  li s0, 0x10000000
  li x1, 0x80FF7F01
  sw x1, 0(s0)
  lw x2, 0(s0)
  bne x2, x1, fail
  lb x3, 0(s0)
  li x4, 0x01
  bne x3, x4, fail
  lb x3, 1(s0)
  li x4, 0x7F
  bne x3, x4, fail
  lb x3, 2(s0)
  li x4, 0xFFFFFFFF
  bne x3, x4, fail
  lb x3, 3(s0)
  li x4, 0xFFFFFF80
  bne x3, x4, fail
  lbu x3, 2(s0)
  li x4, 0xFF
  bne x3, x4, fail
  lbu x3, 3(s0)
  li x4, 0x80
  bne x3, x4, fail
  lh x3, 0(s0)
  li x4, 0x7F01
  bne x3, x4, fail
  lh x3, 2(s0)
  li x4, 0xFFFF80FF
  bne x3, x4, fail
  lhu x3, 2(s0)
  li x4, 0x80FF
  bne x3, x4, fail
  sw x0, 4(s0)
  li x5, 0xAA
  sb x5, 4(s0)
  li x5, 0xBB
  sb x5, 5(s0)
  li x5, 0xCC
  sb x5, 6(s0)
  li x5, 0xDD
  sb x5, 7(s0)
  lw x6, 4(s0)
  li x7, 0xDDCCBBAA
  bne x6, x7, fail
  sw x0, 8(s0)
  li x5, 0x1234
  sh x5, 8(s0)
  li x5, 0x5678
  sh x5, 10(s0)
  lw x6, 8(s0)
  li x7, 0x56781234
  bne x6, x7, fail
  sw x0, 12(s0)
  li x5, 0xFFFF1357
  sh x5, 12(s0)
  lw x6, 12(s0)
  li x7, 0x1357
  bne x6, x7, fail
  sw x0, 16(s0)
  li x5, 0x12345678
  sb x5, 17(s0)
  lw x6, 16(s0)
  li x7, 0x7800
  bne x6, x7, fail
  li x5, 0xCAFEBABE
  sw x5, 20(s0)
  lw x6, 20(s0)
  bne x6, x5, fail
  sb x5, 24(s0)
  lbu x6, 24(s0)
  li x7, 0xBE
  bne x6, x7, fail
  sh x5, 26(s0)
  lhu x6, 26(s0)
  li x7, 0xBABE
  bne x6, x7, fail
  j pass

  .section .text.init
  .globl _start
_start:
  la   sp, _stack_top
  call main
  li   t0, 0x2000001C
  sw   a0, 0(t0)
1:
  j    1b

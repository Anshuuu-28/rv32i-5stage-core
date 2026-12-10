ENTRY(_start)
MEMORY {
  IMEM (rx)  : ORIGIN = 0x00000000, LENGTH = 16K
  DMEM (rw)  : ORIGIN = 0x10000000, LENGTH = 16K
}
SECTIONS {
  .text   : { *(.text.init) *(.text*) } > IMEM
  .rodata : { *(.rodata*) *(.srodata*) } > DMEM
  .data   : { *(.data*) *(.sdata*) } > DMEM
  .bss (NOLOAD) : { *(.bss*) *(.sbss*) *(COMMON) } > DMEM
  _stack_top = ORIGIN(DMEM) + LENGTH(DMEM);
}

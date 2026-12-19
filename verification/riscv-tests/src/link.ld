SECTIONS {
  . = 0x0;     .text : { *(.text.init) *(.text*) }
  . = 0x2000;  .data : { *(.data*) *(.sdata*) *(.rodata*) *(.bss*) *(.sbss*) }
}

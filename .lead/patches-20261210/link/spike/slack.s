  .section __TEXT,__av_slack,regular,pure_instructions
  .p2align 4
  .globl _avra_slack_code
  .private_extern _avra_slack_code
  .no_dead_strip _avra_slack_code
_avra_slack_code:
  .cfi_startproc
  brk #1
  .zero 8388608-4
  .rept 16384
  .cfi_escape 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
  .endr
  .cfi_endproc
  .section __DATA,__av_slack,regular
  .p2align 14
  .globl _avra_slack_data
  .private_extern _avra_slack_data
  .no_dead_strip _avra_slack_data
_avra_slack_data:
  .rept 128
  .quad _avra_slack_data
  .zero 16376
  .endr
  .subsections_via_symbols

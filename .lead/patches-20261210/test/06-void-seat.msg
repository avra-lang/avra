std-avra: a lambda in a seat that answers nothing answers nothing

`fn late(f: fn(E))` and `late((e) -> e.went(1))`, `went` a method answering `int?`: LLVM refused the lambda (avra-8sb5.10.353).
The seat gave its `void` to a call whose receiver was not known yet, so the method was called in a layout it does not
answer in; and the lambda handed back a value its caller never reads. A value not known yet now stays to be learned, and
the lambda lets its value go.

prior: none

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn


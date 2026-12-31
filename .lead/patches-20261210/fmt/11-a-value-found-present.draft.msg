std-avra: a value a test found present is read as what it holds, and so is the left of a `??` that leaves

`if x == null { return 0 }` then `x + 1` was typed present and refused in lowering: an `int?`, a `bool?`, a `float?` or a
flat record stands beside its flag, and the read handed on both. A field's path was refused the same. `as_typed` takes
what is held wherever a node is typed as what stands there, so every reader gets one; `x!` and `x?` over such a name ask
nothing more. After `??`, what leaves now answers nothing, so `x ?? { return 0 }` is what `x` holds — it was still
nullable, and its arms were laid out apart, which LLVM refused. Both ask `leaves`, the one rule of what leaves.

Narrowing a path reaches a read of that whole path: `h.p.x` past a test of `h.p` is still refused.

prior: none for "narrowed guard", "?? return".

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

std-syntax: an inner part is owned by the nearest holder that reads its rule, so a `return` in an arm is its fn's

A `match`'s arms read `arm.body`, which made them an owner of every inner part below them: a `return` or a `?` in an arm,
a `when`'s arm or a map's value was filed under the arms, which never read it, and its fn never saw it. So its value had
no type, `return if c { 5 } else { 6 }` lowered as a branch that answers nothing, and the fn answered 0 — in a program
the compiler built clean, the compiler itself among them (its trap on a syntax error was one such `return`).

A held node now climbs past a holder that reads other rules' parts to the nearest that reads its own. And `leave`
refuses a value that lowered to nothing where the fn answers one, so a lost value is said, never zero.

Proven: std-syntax 96 of 96, types_spec 236 of 236 (avra2); the compiler builds itself; 343 broken programs, none traps.
Witness: returns_spec — nine places a body holds a `return`, three forms each; the first-generation build prints
`5 7 1 9` where the one before printed `0 0 1 9`.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>

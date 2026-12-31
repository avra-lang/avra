std-avra: a slot its type proves is read with no test, and a map is walked in place

A field, a payload, a tag, a closure's capture and a cell were each read by `avra_array_get`, which tests the place
against the length and the box against its kind: the type had already said both. They read by `avra_slot_get` now, and
`avra_array_get` is left to an index, whose place only the run knows.

A walk reads its elements untested too. It counts below the length it read at its start, and its list cannot shrink under
it: a write to a list held elsewhere copies it first, the walk holds the list it began over, and the memory pass takes
the owned twin where the loop, or a call in it, may write. A map's walk reads the map's own two arrays by
`avra_map_walk_keys` and `avra_map_walk_vals`, which every write to the map copies first while they are shared, where it
copied both at the start of every walk. A map whose values are wider than a cell still copies those.

prior: built once for the older compiler (a list walk 40 -> 13 instructions, its two calls gone; the payload half moved no
compile time). Its rows stand in the runtime; avra3 lowered to none of them.

Specs: unwind, unwind_adversarial, dyn, once, consts, contexts, verb_rows, host_rows, parks, lowers, places, stride,
method_values_adversarial, rides. Fourteen cases of a list or a map changed inside its own walk: as avra2 runs them.
Cost: fewer instructions, one core, each run beside its memory (warm-logs/edits-0443..0451, proven-small.*.log):
  a leaf body edit of the compiler, the same 120 questions worked: 31.8, 31.2 G -> 24.0, 23.8 G (293, 315 -> 309, 310 MB)
  a small program of 140 lines, cold: 31.22, 31.02 G -> 28.45, 28.32 G (128, 124 -> 125, 124 MB)
  a library body edit says nothing: the two compilers worked different questions (969 and 167 against 154 and 154).
  Seconds are within the noise of the machine.

Proof: the second compiler and the third, built over an empty store, are one file (41e0eab889b2); the fourteen walks are right
under AVRA_RC_GUARD and as without it; the sixteen kinds are green but .10.329, red before.


Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

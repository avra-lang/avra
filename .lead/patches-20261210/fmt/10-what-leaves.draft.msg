std-syntax: a node leaves where every path through it does, and the `else` of a `let` must

`let v? = x else { … }` was never asked whether its `else` leaves: an `else` that only printed, a `match` with one arm that
returns, a `for`, a lambda or an `&&` holding a `return` each built, and with `x` absent `v` read as 0. A test narrowed past
a part whose last node left, so the same bodies let an absent value be read there as one that stands. `leaves` is the one
rule, its ways declared in the grammar: what exits, the parts a node runs, the parts it chooses among and what must stand
for one of them to run. A node no rule says this of may be passed. The `else` and the test both ask it. 36 bodies by
construct hold it — a lambda, a `spawn`, a `defer` and a quote each hold a word beside their block, so none passes for it —
and the `else` of a `let` that takes a list apart, which reads as a `trail`, is held to the same. A body that leaves is run
over an absent value; the list form is judged alone, as avra3 binds no pattern of a `let` yet. No `else` in std or the
compiler is refused. Over std-avra's 21 files (878 KB) it costs 13 ms beside 126 ms of parsing.

prior: none for "leaves", "diverge"; c-root2 (early exit from a `catch` arm) keeps the block form.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn


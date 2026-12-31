std-avra: a name an `is` binds is seen exactly where the test is known to hold

Right of its `&&`, in the arm an `if` takes by it, in a `while`'s body, each turn its own, and past an `if` that leaves
without it: `if !(x is .V(n)) { return }` binds `n` for what follows. Read anywhere else it is refused by name. Before,
the name resolved over the whole condition and was bound only where the `is` was all of it.

- holding.av is the one walk of what a test makes known. What a name is narrowed by and where a test's name is seen are
  both read from it; a rule says its test once (`narrows`, `negates`, `holds`). typing.av loses its own walk.
- `!` turns a test round, so `!(x == null)` narrows as `x != null` does.
- Whether the other arm leaves is leaving.av's one rule.
- A pattern over a named type asks of the shape under the name.

prior ("binding by is in a condition"): b-docs2 — the old compiler bound under `if` alone, made a `match` at parse. The law
here is wider and replaces that decision of 10-01, as avra-8sb5.10.313 says.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

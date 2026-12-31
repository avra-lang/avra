std-avra: an arm that ends in no value is refused where its value is read

`let x: int = if b { } else { 3 }` gave 0 where `b` held, and nothing said so; a `let`, a `for`, a `while` or an
assignment at the end of an arm did the same. Each was typed as anything at all, so it filled any seat. Each is `void` now,
as an `if` with no `else` is. What nothing reads joins nothing, so a statement's arms may still end as they like.
`while true` ends only by leaving, and stands where any value does, as `return` does.

Ticket avra-8sb5.10.367. prior: none (`sh .lead/prior.sh arm ends no value`).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn






























std-avra: a brace after `catch` is a block unless its first item has an arrow

`f() catch { false }` read as arms, one arm `false` with no body, so a fallback was judged as a pattern and a failure
with no truth reached LLVM. An arm always writes its body now, or is a hole arms fill: the brace is a block where no
`->` follows its first value, and an arm with none after it does not parse. The old grammar has the same law. One file
of 1,632 read otherwise: an old test whose `match` head holds a component's block, read as arms with no body. It is
named before the `match` now.

prior: none for "arms block", "arm body"; c-root2 (early exit from a `catch` arm) uses the block form.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn


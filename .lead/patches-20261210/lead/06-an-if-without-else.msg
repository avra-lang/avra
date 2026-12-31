std-avra: an `if` with no `else` answers nothing

It had no type at all, so it took whatever stood beside it: a body ending in one fit any answer and its fn answered 0,
and an empty arm beside one in a `match` became an empty map and was refused. One constraint says what it is: `void`
unless an `else` or another `if` follows.

The compiler's own source breaks it nowhere: built by this rule, it builds (RC 0). Ticket: avra-8sb5.10.266.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>

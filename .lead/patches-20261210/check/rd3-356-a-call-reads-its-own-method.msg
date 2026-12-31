std-avra: a method's arguments and its instance are read off the method as the call reads it

`[3, 9].fold(z, (_a, x) -> x)` with `z: int? = null` gave 3, and gives 9: nothing said so. A method's own type parameters
were read off the receiver alone, which names none of them, so an argument was handed over as it stood: a lambda answering
`int` where `fold` reads an `int?`. Its instance was read off the arguments in order, so `p.last_of(3, z)` was the one over
`int`. The call's typing holds the member with each of its parameters filled, as a fn's name does; both are now read there.

Ticket avra-8sb5.10.356, its first half. prior: none (`sh .lead/prior.sh generic method instance argument`).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn












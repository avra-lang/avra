std-engine: what is in doubt stands by a count of its reads in doubt

An edit put everything above it in doubt, and settling looked at each of those questions' reads again, though every one
answered as before. Each question in doubt now counts how many of its reads are: one that settles as it was takes one
from each of its readers, and a reader left with none stands again, no read of it looked at.

A question that reads other things than it did, or was in doubt already when the frontier was taken up, has no count to
go by, and its reads are looked at as before. So are those on a cycle.

100,000 questions, 0.9 million reads, an edit that answers alike: 2.2 to 0.8 G instructions. It still walks all that
depends on the edit, to put it in doubt and to clear it: 0.4, 0.8 and 1.6 G at 50, 100 and 200 thousand questions.

`doubt_spec` holds the count to an engine that knows nothing, in one process and taken up by another: a read made twice,
a question that reads something else now, a read that moves and moves back, a cycle.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

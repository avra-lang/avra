std-engine: a query's code is one fact a definition, told beside a trace and a place, and read by nothing

Every question read its query's code as its first read: one trace item more, one place more read, one read more to hold, and
a key hashed a run. On a bench of 100,000 questions that was a tenth of an edit (2.013 to 2.193 G instructions).

Now a definition's code is hashed once, as the engine learns it. A trace holds that hash, compared before anything it read
is looked at. A place of the graph names its query in words it has already, and a frontier keeps each query with the code that
answered there: taken up, a query whose code is as it was costs one compare, and one that moved tells its places moved, as
an input is told. An edit is 2.013 G, what it was with no code hash at all; cold 53.8 and 54.4 G against 55.5 and 55.7.

Code is never read deeper than its definition, for a definition's hash covers all its body reaches. One place tells it beside
a record: a question on a cycle, whose trace reads the cycle alone, so each member names the code that ran it.

`why` says whether a question's code moved, and `moved_reads` still names the code first, so `--why` says what it said.

Over par/10 to 14 and the code-hash mend.

Proven, logs under ~/.avra/warm-logs and ~/.avra/warm-lane/edge:
- the engine's 17 specs green (cq2, cq3, cq4, cq5);
- three pieces taken out one at a time: traces not compared 8 cases red, places not told 8, a cycle not compared 1
  (redcode.sh);
- random worlds against a fresh engine, three shapes, seeds 0 to 1500: 0 wrong (seeds.sh);
- the bench three times each: 2.013 G, 2.193 with the read, 2.013 without any code hash (fine.sh), cold twice (mend2.out).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

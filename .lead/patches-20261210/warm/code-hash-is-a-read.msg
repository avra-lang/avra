std-engine: a query's code is an input its questions read, no part of what they are known by

A question is known by its query, how what it is asked and answers is laid out, and its arguments. Its code is the first
thing it reads: the answer of an input, `@std/engine code`, stamped by the code's own hash. So code that moves works out
again what it ran and nothing that read an answer it left as it was. Before, a moved code renamed the question, and all
above it was worked out again.

Compilers that share a store take turns in it: a question keeps the newest 8 traces as before, and beyond those the newest
of up to 4 other codes; a frontier another code put out is kept under a name of its own, and each compiler takes up its own.
A trace's key turns with the forms traces are written in, so one of other forms is never found.

Over meta/08; each of its questions is laid out, none carries its code.

8 is the trunk's count, unmoved. 4 is a guess: no store here has been seen with more than three compilers in turn. What
wakes it (MEANING's list): a build by a compiler that built before in the same store, working out again what no edit moved.

What the lists cost: over the compiler's own build 304,751 questions keep one, 209 MB together; the middle one is 168
octets, the 99th of a hundred 9.5 KB, the fullest 803 KB (tracep.out). Those hold at most 8 traces each; 4 codes more could
add half as much again, where four other compilers built the same program.

Proven, every log under ~/.avra/warm-logs:
- the engine's specs, 13 files (cm.out). compaction_spec's "a compaction told before it runs" is red, and red over
  meta/08 alone too;
- 7 pieces taken out one at a time, each seen to fail (cmproof.out): no code read 8 cases, a stamp that never moves 7,
  code told by nothing 1, a cycle's trace naming no code 1, traces kept whatever their code 2, one frontier whatever the
  code 1, a frontier of other forms read 1; the same over par/10 (chain.out);
- random worlds against a fresh engine, three shapes: seeds 5000 to 6200, 0 wrong (cmproof.out), and 0 to 1500, 0 wrong
  (seeds.out); with the stamp broken, every shape is wrong within 40 seeds.

avra-8sb5.10.292

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

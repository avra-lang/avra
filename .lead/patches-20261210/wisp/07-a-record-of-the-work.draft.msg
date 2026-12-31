std-engine, avra3: every build leaves a record of the work it did

`build/last-build.work`: for each family of questions, how many were worked out, how many of those the same one twice, how many answered
as their newest kept answer does, and the time they took of their own; then the instructions the build ran, its children's with them,
and the most memory one process of it held. Work done on other cores is counted by the core and joined by the process that forked it.
Nothing is printed and no word asks for it: `wisp2 measure` (the next patch) reads it, and prints every field of it.

On macOS a child's instructions can be read only between its end and its reaping, so the runtime's own wait for a child
(`avra_reaped`, runtime/avra_instructions.c) reads them there. Another system counts none, and the record says none.

Lane WORK's 01 and 01b as one patch, recut over PAR's 22 (48b216abf1). Left out, since `measure` prints none of it: `--why-work` and why_work.av; `woken`;
code_moved; reads, reads_most, proved, fallen, reads_checked; octets owned and held; the frontier's rows; here and ahead told apart;
ended_well; a child's peak of its own; steps as records; the rewrite of times.av; the old record removed before a build.
Mended in it: a core's children's instructions were lost, and a forked core began with its parent's count.

What it does not count:
- the children of a child, unless that child is a core: a link through clang counts clang, not the linker it runs;
- two cores that work out one question count two worked out, none "again": one core set beside four shows it;
- an input looked at again and found as it was is no question worked out;
- a question let go when an input moved, and asked again in the same process, counts as again.

Running list, entry 230:
230. **One line of C stands for avra2's header rule alone (12-11, WISP).** `int64_t avra_instructions_run(void);` in
   `packages/std-process/src/c/std_process.c`: without it avra2 refuses every program that uses @std/process (type.extern_unheaded). avra3 does
   not ask for it. FIRES: avra2 no longer runs any spec.

@CHECKS@

prior (.lead/prior.sh "build record instructions work counted", "wasted work recomputed"): none.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

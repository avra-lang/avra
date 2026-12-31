runtime, std-process, std-engine, avra3: a build's record says the instructions it ran

A build's milliseconds move by up to 75% with what else the machine does; its instructions moved by 2.2% at most over 80
builds, quiet and busy. So the record a build leaves holds them: its own and those of each process it waited for. macOS
keeps no sum for children, so a child's are read after it ended and before it is reaped, in the one wait the cores and
@std/process now share (avra_reaped). None, never 0, where the system has no such count.

Over work/01. A core's are counted where it is reaped and never again where its record is joined. A link through clang
counts clang and not the ld it runs.

Tried: the wait alone, by a C program (a loop counted, a killed child, no child). Not built with avra3 yet.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

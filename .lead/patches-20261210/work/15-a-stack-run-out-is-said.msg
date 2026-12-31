runtime: a program whose own stack runs out says so

A runaway on the main stack ended as a bare signal (139), in a whole
build and a development one alike; only a task's overflow was said. The
handler is now its own file, avra_stack.c: it runs on a stack of its own
from the program's start, scheduler or none, tells the guard below the
main stack and a task's guard from any other fault, and ends with
avra_trap's words and status 2. A fault in no guard is the crash it was.

prior: none ("stack overflow", "overflow guard", "probes"). Not avra
10.346: that one is C compiled by a clang that is not Apple's, which can
step over a guard whole.

What it costs a start, on this Mac: 8.5 us in the middle of 41 runs, 6.6 the
least (a signal stack and two handlers set). On Linux pthread_getattr_np also
reads /proc/self/maps: not measured.

Seen to fail first: "main's own overflow" in fiber_adversarial_test held
the bare signal as right, and answered 139 before. 40 checks pass on this
Mac, arm64. Linux's side (pthread_getattr_np) compiled nowhere yet: MEANING 222.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn


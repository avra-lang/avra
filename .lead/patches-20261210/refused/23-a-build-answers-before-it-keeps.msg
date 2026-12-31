std-engine, avra3: a build says its answer before what it learned is kept

A build kept its frontier, then said where its binary stands: 0.5 s of a compiler's edit and 7 to 11 s of a cold build
were waited for by who only wanted the binary. A process forked from the build, its heir, keeps it now and ends.

- The heir holds a lock of the store for as long as it lives, `keeping/<program>.lock`, taken before the fork. The next
  build of that program waits for it, then begins from what it kept.
- A frontier is named last, so an heir ended part way leaves the one that stood before. What it said is told by the next
  build.
- An engine that holds under 500 answers keeps them itself: that takes 2 ms, less than a fork.
- A generator's tool keeps before it ends (`AVRA_KEPT_HERE`), since its maker may begin it again at once; so does the
  first process of a container, which nothing outlives.

Stands over link/13, which asks for the user's directory before a fork.
prior: the old compiler did this (a forked process kept what it learned, runtime `avra_cores_heir`); avra3 had no heir.

Built and timed (front/done/8ab-a1-heir.sh.out; one fn added, time until the prompt is back):
- compiler: 7.3 to 7.4 s before, 6.3 to 7.0 s with it. The step itself 1.1 s, now 8 ms. The second of two in a row waits
  1.1 s for the heir and is no slower than before: 7.8 and 8.1 s, now 7.4 to 8.1 s.
- 140 lines: the step 11.6 ms, now 3 to 6 ms; the whole edit within its own noise, 145 to 179 ms both ways.
- 3 lines: no fork, 2 ms as before.
- The compiler's heir holds 184 MB of its own, where the build held 760 MB.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

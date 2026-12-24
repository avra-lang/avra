# avra3 on Intel: the brief of the first cloud agent

Tasks: avra-35ol.314.3 (the compiler on x86_64), then avra-35ol.314.4 (a set of saved results for it). The list is
agenttasks.sh, workspace `avra`. Where its connector does not answer, write the same words into `cloud/PROGRESS.md` on
your branch: the lead copies them over. The whole plan is `docs/2026_12_23_CLOUD_AGENTS.md`.

## Where it stands

- `bash bootstrap/linux/start.sh bootstrap/avra3-seed.tar.gz std-engine` takes a bare Ubuntu 24.04 to a compiler that
  builds itself to the same file. **Shown on ARM only**, in a container: 4 cores, 16 GB, LLVM 22.1.8. The three builds took
  410, 375 and 438 s; the peak was 9.4 GB of memory; the store grew to 9.6 GB, so have 25 GB free.
- The compiler's emitted text names no processor, and all 32 parts of it compile for x86_64. **None has been run there.**
- On ARM, trunk's suites pass whole: std-engine 557, std-avra 3,130. In that container std-engine had 547 passed and 6
  failed; it ran as root, and three of those specs lay files nobody may read, so root is the first suspect, not proven.

## What to do, in this order

1. Run the line above, in the background, its words into a file. Read `two and three are the same … octets`.
2. Run std-engine's suite, then std-avra's: `build/cloud/avra3-two test packages/std-avra`. Compare with ARM's counts.
3. Mend what is wrong on x86_64 alone. One commit a fault, each with a case that is red without it. Name the cause you
   showed, never one you guessed. Where a fault is not Intel's, file it and leave it.
4. Done when: it builds itself twice to the same file, and passes the suites ARM passes.
5. Then 314.4: ten lines of design to the lead before any code. A new machine should run its first test within 10 minutes.

## Rules

- `CLAUDE.md` and `CODING_GUIDELINES.md` hold. Every commit's first line names its task id.
- Commit under a no-reply address (`git config user.email`): this repository is public. No key, token, private address or
  private name goes into a file, a commit or a message.
- Push after every commit. The machine pauses minutes after a turn ends: files stay, running work is lost.
- Run everything on your own machine. `wisp2 remote` and the runners are the Mac's; you hold no key of theirs and need none.
- One heavy run at a time: a build of the compiler holds up to 9.4 GB.
- You never land and never push to `trunk`, `main`, `warm-runner` or `warm/*`. Say `READY <branch> <sha>` on the task, and
  the lead lands it.
- Speed is judged on ARM. Say what you measured, on which machine, and nothing you did not.

# EVERY AGENT, EVERY HARNESS: READ THIS FIRST

Claude, Pi or any other agent: these rules hold for you, lead or lane. They are loaded at every start
(Claude by the SessionStart hook, others through AGENTS.md, which is generated from this file and CLAUDE.md
by `sh .lead/agents_md.sh`). Owner's word, 12-13: non-negotiable.

**To build or test anything heavy: `./wisp2 remote run "<line>"` or `./wisp2 remote test <package> --runners 4`,** from any worktree (§8).
It is the one way to run on another machine.

## 1. No task, no work
- Current work is under `avra-35ol` (the one compiler epic) and `avra-sgcq` (ways of working). Epics labelled `not-current` are not taken from before cutover.
- Every piece of work, however small, is a task in `.tasks/avra.db`, through the `tasks` CLI only
  (`export TASKS_DB=$PWD/.tasks/avra.db`). Never raw sqlite, never another task list (no `.pi/tasks`,
  no pi-tasks, no rpiv-todo, no TodoWrite, no claude-mem work_state for this repo).
- Find or create the task BEFORE acting. Search first (`tasks search <words>` / `tasks list --parent <epic>`); when the lead hands you work it names the task id, and you do not file it again. Every commit message, queued job name and patch message names its task id.
- A lane is a task; its children are its pieces.

## 2. The task holds the state, written as you go
At every step (not at the end) the task you work on says, as a comment or its fields:
- OWNER: which agent and session; TREE: the folder; PATCH: the patch file; PROOF: the job or spec run and its verdict;
- NEXT: the one next step, concrete enough that a stranger can do it.
If you run out of tokens mid-step, the next agent continues from the task alone. Nothing lives only in your head,
a chat, a scratch file or a queue script.

## 3. Starting, and handing over
- A lane never ends its turn on an acknowledgement or with no work in flight: after a report it takes its task's NEXT at once, unless that NEXT is a decision it asked the lead for. An idle lane is a defect (12-14: four lanes sat idle 2-6 hours after "noted").
- At start run `sh .lead/handoff.sh`: it prints the open work from the tasks db, the queue and git. Trust it over
  any document, including this session's own memory of what was done.
- You never write a handoff by hand. Keeping §2 IS the handoff.

## 4. Closing
- Before READY, a change runs the specs of EVERY package it affects, never a hand-picked set: `./wisp2 affected` names them (the touched packages plus everything that reaches them), judged on the trunk it lands on. Two landings on 12-14 broke trunk by testing only the package they edited.
- Until avra-drer.15 is fixed: a spec failure reading "a body not lowered yet was reached ... untyped subject" is NOT evidence against a change (bad answers kept in avra2's .avra-cache on runners); rerun with that package's .avra-cache moved aside. `--own-store` does not empty .avra-cache.
- Specs run by `./wisp2 remote test <package>` (on this Mac: `--here`), and no other way: it judges each file by its case count, a file with no count is "did not run" and red, and `--beside <log>` names only added failures.
- A compiler or engine landing's five-row table (nothing changed, leaf body, private fn added and called, library body, generator-module body; time and peak memory) is made by one command: `./wisp2 remote run --whole --with-commit <trunk hash> <task> './wisp2 measure landing --before <trunk hash>'` (both sides are built by the tool, the before from that commit and the after from the tree as it stands, each named by digest; a lane never passes its own after), on a runner. Tables made before 1ad05cf35a are void (both sides shared one store).
- Every test log is read by `sh .lead/bin/verdict.sh LOG` (or `--compare BEFORE AFTER`), never by a grep of your own: a log with no "N failed, M passed" count is DID-NOT-RUN, a failure, and a comparison with such a side is VOID.
- A change to the compiler or the engine lands with a BACK-TO-BACK table on one copy store, the shared builder against the change: nothing changed, leaf body, private fn added and called, library body, generator-module body, each with time and peak memory. A row slower beyond noise is named in the patch's message and has a task, or the change does not land.
- A task closes only with its proof: the commit sha that is in the trunk (`git merge-base --is-ancestor`), and the
  spec or build verdict that proved it. A revert reopens the task.

## 5. Never
- Never delete or empty `~/.avra/shared-store`, the MBP's `~/avra-runs/shared-store`, any `build/`, or a worktree.
  Room is made by `sh tools/free_disk.sh 6000` and `~/.avra/xk/packed-blobs.sh`, silently, never by asking the owner.
- Never ask the owner about disk; never stop to wait for a word about it.
- A compiler carrying an unlanded storage layout never writes to the shared store: its jobs use a store of their own. A copy store lives only inside the job that makes it: made at its start, deleted at its end, never kept between jobs.
- Never build or name a compiler of your own. The judge is the one named in `.lead/README.md` ("Which compiler
  answers"); avra3 (`packages/avra3`) IS the new compiler and its CLI.
- Never more than one heavy job at a time on this Mac: heavy work goes to a runner (§8), and what needs this Mac's own store or clock is a queued script in `~/.avra/front/`, run by the
  queue; one small run beside it through `~/.avra/xk/light.sh`.
- Never poll in a loop for minutes; queue the job, do other work, read the result once.
- No Python, no `make`. No commit to code without its spec run green over the tree it lands on.
- A change to the compiler is judged by its own compiler: `./wisp2 remote test <task> <pkg> --own-compiler` (two generations built from the lane's tree, diffed against trunk's run).
- Never skip the pre-commit hook (`--no-verify`), not even for a local WIP commit. A worktree with no compiler for
  the hook moves its work as a patch (`git diff > p`, rebase, `git apply`), never past the hook.

## 6. Before designing anything
`sh .lead/prior.sh <words>` (what was done, refused or decided before); the patch says what it found.

## 7. Where things are
- Start page: `.lead/README.md`. Language and code law: `CLAUDE.md`, `CODING_GUIDELINES.md`.
- Owner's standing rules collected across sessions: `~/.claude/projects/-Users-tristan-projects-tristanMatthias-avra/memory/MEMORY.md`
  and the files it names. Read it at start; it binds every agent, not only Claude.

## 8. Running on another machine: `./wisp2 remote`, and nothing else
| You want | Run |
|---|---|
| a command over this worktree as it stands | `./wisp2 remote run "<line>"` |
| a package's specs, shared over runners | `./wisp2 remote test <package> --runners 4` |
| a compiler build, which wants the memory | `./wisp2 remote run --whole "<line>"` |
| what stands, who is on it | `./wisp2 remote list` |
| to end what a killed client left running | `./wisp2 remote cancel` |

- No commit, no push, no runner to name or start. About a second where one is up, 20 s where none is. The status is the line's own.
- Files the line makes or changes come back, but for what git ignores; one changed here too stays yours. `test` brings none back.
- A lane runs one line at a time; another waits for it. A runner that dies is replaced and the line begins again, so it may run twice.
- Not for: a number to compare with this Mac's, or the shared store here. Those are queued (§5).
- Never ssh to a runner, never start one by hand, never write a second script for this. What it lacks is a task, and is added to it.
- WAIT WITH IT, NEVER POLL: `./wisp2 remote test --wait <task> <package>` blocks for its verdict, and `./wisp2 remote wait <run-id|log>` blocks on a run already started; never `sleep` or re-run a check in a loop.

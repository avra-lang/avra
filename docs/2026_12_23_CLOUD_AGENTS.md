# Agents on cloud machines, over one shared store

Task: avra-35ol.314. Status: owner approved the direction and the public source on 2026-12-23. Nothing here is built yet
except where a line says so.

## What we want

Agents work on cloud machines instead of on one Mac, move there one at a time, and never work out again what another
machine already worked out. The Mac and its runners keep working as they are until the cloud does better.

## Decisions

| Question | Answer |
| --- | --- |
| Where agents coordinate | One task list, agenttasks.sh, for every agent, local or cloud. A task holds its owner, tree, proof and next step |
| Where the source lives | The public repo: a branch with one commit a landing. The full history stays private, since it holds three files over 100 MB, which GitHub refuses |
| Where kept answers live | The packs on the repo's GitHub Releases, as today. Git is not the store: GitHub refuses files over 100 MB, and one segment measured 1,108 MB |
| Processors | One store and one format. Each processor fills its own part, because every kept answer also rests on the runtime's compiled objects, which differ by processor |
| What a machine fetches | The whole small pack a landing added, never one answer at a time: a compiler edit makes 45,132 lookups, about 760 s at the request rate measured |
| Private notes and unfinished work | Encrypted, on the `backup` release, with a key the runners do not have |

## Steps

Each step has a test. A step that fails its test is mended or dropped before the next one that rests on it.

| Step | What | Task | Passes when |
| --- | --- | --- | --- |
| 1 | A landing sends only what is new, and a runner lets old copies go | avra-drer.133.84.45, avra-drer.133.84.5 | No runner is too full to take a whole build |
| 2 | Only the runners' own branches can read the runners' keys | avra-35ol.314.1 | A changed workflow on another branch is given no key |
| 3 | The source goes public, without `.lead` | avra-35ol.314.2 | The look for keys finds nothing, and a fresh clone builds |
| 4 | The first cloud agent makes avra3 work on x86_64 | avra-35ol.314.3, avra-35ol.231 | It builds itself twice to the same file, and passes the suites ARM passes |
| 5 | An x86_64 pack beside the ARM one | avra-35ol.314.4 | A new machine runs its first test within 10 minutes, and an edit takes at most twice a runner's time |
| 6 | Two agents, then four, then eight | avra-35ol.314 | Three working days at each size, no work lost, and no fewer landings a day |

Step 1 stands on its own and helps today's runners. Steps 2 and 3 come before any cloud agent starts.

## How the first cloud agent starts

1. An ARM runner writes the trunk's compiler out as LLVM text (`avra3 emit`). The text goes up as a release file.
2. The cloud machine is Ubuntu 24.04 on x86_64, with 4 cores, 16 GB of memory and 30 GB of disk. It installs LLVM of the
   very patch version the text was made with: the compiler refuses any other. The runners have 22.1.2 today, and
   Ubuntu 24.04 is offered 22.1.8, so one version must be chosen first.
3. It compiles the text, then builds the compiler twice with the result.
4. It runs std-engine's and std-avra's suites and compares the counts with ARM's.

Costs are judged on ARM only: the tables count instructions, and the two processors count differently.

## Rules for a cloud agent

- Its work is a task on the shared list. It says there what it holds, what it proved and what comes next.
- It pushes its branch after every commit. A machine pauses minutes after a turn ends: files stay, running work is lost.
- It holds no key: not the packs', not the runners', not the release's.
- It never lands. A landing is made in one place, by the lead, from a branch and a commit named on the task.
- A branch comes home by `git rebase --onto`, since the public branch has other commits than the trunk. Each public
  commit names the trunk's commit it copies.
- It follows CLAUDE.md and CODING_GUIDELINES.md, as every agent does.

## Not now

- A store server of our own. Release files answer over plain HTTPS, for a part of a file too.
- One set of answers for both processors. It changes what every answer rests on, to save one fill a landing.
- Building x86_64 from an ARM machine. A native build gives the same with less work.
- Fetching single answers. Look again once records lie in the order a build asks for them.

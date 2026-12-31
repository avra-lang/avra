# The compiler's cold build: 279 s on 3 cores (z3, 21:34, this Mac in use; y3 was 274 s)

`--time` gives the asking process alone, and no CPU. So I looked on from outside at the landing's own cold build (z3): every
process's CPU twice a second, and a second of stack samples every 6 s. `cold/seen` holds it. A process that ended between two
looks lost up to 0.5 s, so CPU is a little low. Small programs ran through light.sh with the shared builder of 21:16.

| step | wall | CPU, all cores | cores busy | done more than once | bound below, 3 cores |
|---|---|---|---|---|---|
| start, files, signatures (the asker) | 6 s | 6 s | 1 | not seen | 6 s |
| generator tools (`image_parts`) | 28 s | 52 s | 3, then 1 for the last 9 s | one tool takes no second core once it has begun: it ran 24 s on one | 17 s |
| `reached`, 1st long stretch | 33 s | 33.5 s | 1 | a companion's text made again for EACH of its items | under 1 s |
| `reached`, 2nd long stretch | 33 s | 33.2 s + 2.3 | 1 | the same text, again for each item | under 1 s |
| `reached`, 3rd | 14 s | 14.2 s | 1 | not identified (typing, by the samples) | - |
| `reached`, about 35 waves | 59 s | 64 s + asker 9 | 1.2 | `seat_escapes` types a whole definition that is kept typed already | 24 s |
| `image`: 12,140 objects | 91 s | 268 s | 3 | each module optimizes the small bodies it carries: 4.5 fns a module, 1 its own (889 modules of a small program) | 89 s |
| link, what was learned kept | 9 s | 7 s | 1 | not looked at | - |
| the whole | 279 s | about 490 s | 1.75 | | 163 s |

Found:
- **A companion's text is quadratic.** `text(file)` of a made file is a plain fn; `piece_text` calls it once an item, in
  `item_faces` and again in `item_definitions`. A type with 20, 40, 80 kept questions, one core: 1.5, 5.9, 24.1 s in EACH of the two.
  `package.av` has 85. That the two 33 s stretches are these two is read from the samples and the size, not from a count.
- **`seat_escapes` (package.av:1316) calls `typed_definition`, the work, not `typed_file`, the answer.** 182 asks took 19.6 s on
  one core in the prelude edit of 12-10. `lowering_read` already gives the tree and what each name reads.
- **LLVM is 85% of the cores' time in `image`** (4 samples: 80, 81, 85, 90%). LINK measured its own LLVM at 42-54 ms a module
  against 16-26 optimized, on modules of 854 instructions; ours hold 75 on average, so the factor here is not measured.
- A wave waits for its slowest piece: three of the later waves held one core for 10, 8 and 2 s.

## Five changes, by seconds saved (3 cores)

| | change | saves | how known | owner |
|---|---|---|---|---|
| 1 | a companion is spelled once | ~65 s | the two stretches, nothing else ran in them | CHECK: written, check/08; applies to the trunk alone (`git apply --check`), not built alone |
| 2 | the optimized LLVM | 40-47 s of `image`, ~8 s of the tools | bound: 85% of 91 s at LINK's 2.1-2.6 times | LINK: written, link/06 |
| 3 | objects made beside the front end, from one pool, not wave by wave; a tool asks for cores again | at most 38 s after 1 and 2 | bound: idle core time left in `reached` | PAR: planned as P24, no patch seen |
| 4 | `seat_escapes` reads the kept typing | 7 s, up to 20 where it sits in a long tail | 19.6 s CPU on one core, edit of 12-10 | CHECK or me: new, a few lines |
| 5 | six cores in place of three | about 40 s after 1-4 | bound: 260 s of CPU left, if it spreads evenly; four of this Mac's eight cores are slower | PAR: needs par/12-14, 3.9 GB are held at three |

**1-4 end near 115-125 s, and six cores near 75-85: not 45.** What is left is then CPU, half of it emission. The next thing to
measure is how much of LLVM's time goes to carried bodies (4.5 fns a module) and to setting up a module (about 15% in one sample).

Not done: no count of work repeated between cores (needs my 01 patch built); the 14 s stretch; nothing built with any of the five.

# What was already done: read this before starting anything

Owner, 12-11: "look over ALL the markdown files in this repo and extract out what is already done and STOP REWORKING".
709 documents read whole on 12-11 by sixteen readers: every `.md` of the checkout, the archives, and the 225 that stand only on old
branches. Their tables are in `.lead/prior/`, each row with the document, the line, the number then, and what avra3 has today.

**Before any job starts:** `sh .lead/prior.sh <word> [word…]` with the words of the idea. Say in the patch's message what it found, or "prior: none".
A row is changed the minute its work lands or is refused. Numbers are the old compiler's unless a row says avra3.

## 1. Speed: done before, missing in avra3
Ranked by what it can take off a warm edit, then off a cold build.

| # | What | Then | Who, state (12-11) | More |
|---|---|---|---|---|
| 1 | A standing answer is not looked at again: only what the edit put in doubt is | 108,673 looked at for ~70 worked (avra3); one old pass 230 -> 2 ms | LANDED 48b216abf1 (par/22), a body 1.9 -> 0.35-0.55 s, a generator's 5.8 -> 1.0 s, 108,674 -> 16 looked at; its proof runs | a-compiler1 5-7, c-root2 1 |
| 2 | The build answers, then keeps what it learned | avra3 waited 0.5-1.2 s of a compiler edit, 1.5-2.3 s cold | REFUSED 12-11 (section 3): par/22 keeps an edit in 0.04-0.10 s with no second process | e-lead1 1 |
| 3 | A standing library and a small overlay instead of a whole link | 0.04 s a link | LINK, link/04 after .340 and the names | e-lead1 3 |
| 4 | Lower optimisation for a build under edit | cold 110 -> 70 s, an edit 9.4 -> 3.1 s; the product 22-31% slower | lead, front/8ab-a2-levels.sh | e-lead1 2, speed 3 |
| 5 | Reads a type proves need no test; a list or map walked in place | 40 -> 13 instructions; 19.6 -> 3.1 ns an entry | WARM, written, specs running | e-lead2 1, a-compiler2 1 |
| 6 | The grammar laid down as data | 17.5 ms of every avra3 edit; check 88 -> 55-76 ms | WARM, after 5 | a-compiler2 2 |
| 7 | A whole-program question asked once a file | one mend 7.6 -> 1.8 s | WORK, `reached` mended, the table running | c-root2 2, d-archive1 7 |
| 8 | Reads of whole name lists as one digest | 2.27 M of 5.31 M edges; longest list 15,807 -> 3,420 | counted on avra3 (PAR): 1.48 M of 2.92 M edges are of `layer_entry`; MEANING 223 | g-branch1 2, b-docs3 2 |
| 9 | Machine code made beside the front end, one pool | at most 38 s of a cold build | nobody; after 1-4 | e-lead2 3, d-archive2 4 |
| 10 | An answer cheaper to work out than to read back is not kept | 52.5 -> 20.3 s cold, 178 MB less | nobody; needs WORK's table | d-archive1 5, e-lead2 6 |
| 11 | Layouts and declarations asked by a type's number, remembered | 6.5 M asks -> 0.37 M; 6.7 -> 1.7 s | nobody; count first | e-lead1 5 |
| 12 | A list in a field grows in place, mended once in `handover` | 26 places today | WORK, after `code_hashes` | a-compiler1 3 |
| 13 | `Result` with a bool or float side not boxed | -22.7% instructions a call | WORK, after 12 | a-compiler1 1 |
| 14 | Bodies only a `once fn` reaches made for size | compiler -14.4% | WORK, with the leaves' rule | a-compiler1 4 |
| 15 | The library's answers shipped, proven by one compare | a program's check 5.7 s -> 0.1 s; once made small edits 2-5x slower | nobody; measure first | e-lead2 5, g-branch3 7 |
| 16 | An answer moving out of its own cell takes no count; a pack that dies where it is made | 22.7 M of 61.6 M pairs | nobody; after the checker of section 2 | a-compiler1 10, g-branch4 9 |

## 2. Right answers: checks the old compiler had and avra3 lost

| # | What | Who, state | More |
|---|---|---|---|
| 1 | An independent check of every retain and release; found a real read of freed memory | FMT, given | a-compiler1 2, d-archive1 1, d-archive2 1 |
| 2 | Kept answers worked again and compared (`audited`): built, never called | PAR widened it to what stood by its reads (par/22), WISP's `prove` calls it | a-compiler3 1 |
| 3 | Every source edited once: 9 of 315 were wrong after two edits looked sound | WISP, `prove`'s second patch | g-branch2 3 |
| 4 | Generators lose a type's body, defaults and `///` without a word; `@std/config` then makes nothing | avra-kkm3, P1, nobody yet | g-branch1 1 |
| 5 | A generator that reads the clock or a file keeps its answer; no limit of time or memory | WARM, in the const patch | g-branch2 1, 5 |
| 6 | Laws avra3 says nothing of: an extern against its C header, a trailing block's seat, `@sealed`, `@must_use`, two annotations of one name, a generic fn nobody calls | CHECK, the sweep of 1,511 cases; `.lead/LAWS.md` | e-lead2 7, a-compiler3 3, 4, 9, b-docs1 1, 2 |
| 7 | Resources close themselves (owner, 11-29); a task spawned as an argument is joined; a `while` sees its deadline | nobody | g-branch3 1, b-docs3 4, 5 |
| 8 | Integer overflow traps (owner approved 10-21) | nobody; measure the cost first | b-docs3 3 |
| 9 | Tests: many at once, longest first 312 -> 75 s; a kept result's key; 1,204 refusal cases 1,107 -> 486 s | TEST | g-branch4 1, 2, a-compiler2 3, 4 |
| 10 | `embed`, `{ ..a, x: 3 }`, sort by any key, string patterns with holes | owed before the old compiler goes; nobody | g-branch2 2, b-docs3 10, b-docs2 4, 10 |

## 3. Tried and refused: not again without a new reason

| What | Why |
|---|---|
| A process that stays (a daemon) | the owner, more than once |
| A forked process that keeps what a build learned after it answered (meta/23, patches-20261210/refused) | measured on the compiler: an edit 7.3-7.4 -> 6.3-7.0 s, keeping 1.1 s -> 8 ms, 184 MB and a second process; nothing gained at 140 lines. par/22 takes the cause away: the graph of reads lies as one blob, an edit keeps in 0.04-0.10 s (PAR's figures). What is left is 1.5 s of a cold build and of one now and then that lays the graph anew. Worth asking again only if that laying grows |
| Memory mapped files; asking again inside one process | 12 ms gained, 0.7 GB more |
| Reads flattened, what a read reads listed too | 33.3 M edges against 13,578, 4 GB |
| Frontier parts in columns | no gain, the file 63-81 -> 96-114 MB |
| Whole-file answers in place of item answers | reworked files nobody edited; only OVER item answers |
| A whole-program walk cut to one answer a declaration, unpriced | cold 6.7 -> 17.1 s |
| Answers lent to the caller, "Grown" | under 0.4%; parked |
| Counting boxes to rank a layout | 70 M fewer boxes gave 0-2% CPU; count reads and retains |
| Rule findings, per-unit proofs or placing memory spread over cores | 0-3% |
| `ld -r`, incremental links | no gain beside an overlay |
| -O2 or -O3 over -O1 (old compiler) | nothing gained |
| jemalloc; three mallocs made one; a stronger pointer hash; a Swiss-table map | none; 2.7x worse; 1.6x worse; 44.8 against 24.6 ns |
| A cap on the parser's depth | 18% less memory, twice the time |
| Text as a rope; short text inside the value | C needs one run of octets; one counted box does it |
| A depth of optimisation by equal SIZE of two generations | equal size is not equal octets |
| Larger or paid runners | the owner, 11-29 |
| Pinning toolchain files | at most 0.8% of a no-op |
| Checking a kept answer's reads first | an interface edit 41.1 -> 17.5 s, a plain edit 5.0 -> 7.5 s: time both kinds |

## 4. Words of the owner that no one was carrying
Overflow traps (10-21) · resources that close themselves (11-29) · `picture logo { … }` in place of `asset` (10-18) · the documentation design, ruled
on and measured (g-branch1 7) · `id<T>` before the switch (11-27; its step C0 first) · the type solver whose order can change a type (12-08, due since the
compiler builds itself).
Said both ways, so one word is needed: whether a file's stamp may stand for its octets. avra3 trusts it, with a guard for young files (d-archive2 10).

## 5. Waiting projects: take these, do not write them again
UI's one binary frame (branch `avra-lane-ui-frame-format`, 8a39c4a7), the iPhone host and bench (`ios-spike`), the graph product
(`feat/graph-selection`), the cache's write layers (75ed94baeb), the list for WebAssembly (b-docs2 9).

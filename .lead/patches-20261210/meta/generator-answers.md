# The first build after a landing makes every generator answer again: 71.9 s of 84.4 s

prior: none (generator tool key code hash; generators_by; compiler moved; tool code)

**Answer.** Key a generator's answer by the code it reaches and by what emits that code, not by the whole compiler; ask all the
codes in one run. Then 0 of the 415 answers should be made again after a landing that moves no tool. Expected: 1.5 to 2 s. Not built.

## What was measured
| What | Number | Log |
|---|---|---|
| Answers made again | 415, 47.4 s | meta-lane/first1.log |
| Codes asked again | 18, 24.5 s | the same |
| The build with nothing changed | 2.4 s, or 0.07 s with the build's own last answers | row0.log, row.log |
| Codes that differ between three compilers (41e0eab889b2, 712fc86d0c4c, d3b036c4f801), small program, 7 calls | 0 of 7 | meta-lane/gprog.sh |
| Its 2 tools, built by 41e0eab889b2 and by 712fc86d0c4c | the same octets | the same |

Not measured: the codes of the compiler's own 18 calls across two compilers. WORK's change to how a code hash is worked out
moves all of them once, at its own landing.

## What keys an answer today
- `AvraGeneratorAsk.made` reads `AvraToolCall.code`, which is `"<by> <code>"`.
- `code` is the hash of all the call reaches, said by a built tool. It is right by itself for what the call does.
- `by` is the code hash of avra3's `ran`: the whole compiler. One printed word moves it, so all 415 go.
- On the trunk `by` is not there at all: one compiler's answers are read by another. That is the fault 12 mends, too widely.

## Why it costs 72 s and not 5
The answers are asked again ONE AT A TIME. Whether the kept image stands is told by asking what it read in order, so
`made_ahead`, which asks all at once, is never reached.
- 18 tools of one call each are built, about 1.4 s each. Asked at once it is 3 tools, one a package.
- 415 tool runs, about 0.11 s each. Asked at once it is 3 runs.
link/12 met the same thing with objects and mended it with `objects_owed_ahead`.

## The change
1. `code` is `"<emits> <code>"`. `emits` = `emission()` (the C that emits, LLVM, the runtime's layouts) and the code hash of
   std-native's passes, which `emission()` does not cover. Where no tool says a code, `by` stays in, as today.
2. `code` still READS `by`, so another compiler asks it again; the same words come out, and `made` stands.
3. The codes are asked at once before the image is (`generators_owed_ahead`, beside `objects_owed_ahead`).
4. What the compiler writes around a call (the program of a tool, the ask's literals) becomes a question of its own that
   `made` reads: its answer is the text, so it moves an answer only where the text moves.

## What is still made again, and why
| What moved | What tells |
|---|---|
| The generator, or anything it calls | its code |
| A shape of `@std/meta` | its code (layouts are in it) and the ask's literals |
| How the compiler writes the tool or the ask | the text, 4 |
| Lowering | the code, worked out by the new compiler |
| Memory pass, emission, runtime, LLVM | `emits`: all 415, rightly |
Still open: what of the runtime's C `emission()` covers is taken from its doc, not checked.

## The 18 codes, 24.5 s
They must be asked of a new compiler. Asked at once: 3 tool builds side by side, about 1.4 to 2 s.
If that is over 2 s: a tool is built only to print its codes, and the front end knows them before any object or link. A build that
stops there and says them needs no link. A second step, only if the first misses the number.

## How it is shown
`gprog.sh` (7 calls), then cases in generated_spec:
1. Another compiler, same tools: 0 answers made. Today: all of them.
2. The generator's body edited: only its own answers made.
3. `emits` moved: all made.
4. An ask's literal written otherwise: that answer made.
Then the compiler, built by one that differs by a printed word (8ac-d's `ix` step): 0 of 415, under 2 s beside nothing changed.

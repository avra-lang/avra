# Work done again, ended by construction: the choice taken away

Design for the owner's yes; nothing here is built. Task avra-drer.133.14.17.

## In plain words

The compiler works by asking questions and keeping the answers. Today a PERSON decides three things for each question:
whether its answer is kept, what name it is kept under, and how much of it a reader depends on. Each slowdown of this
week was one of those three, chosen wrong by hand:

| what happened | the choice made wrong | what it cost |
|---|---|---|
| `pieces` read a whole file on every call | not kept at all | most of 226 s for one test's first build |
| `layer_entry` answered everything a type declares | depended on whole: one method added moved it for every reader | 65,121 answers worked again, 178 of them different; 53 s |
| `own_said(path)` says the same of the package whichever program `path` is | one answer holds a part that needs `path` and five that do not | 60 s in each of 186 test files, nearly all of it the reading above |

The end is that nobody makes the choice. What to do with each:

- **3, depend on the part read: BUILD FIRST.** A reader that looked at one member of an answer is worked again only when
  that member moves. The largest saving, and half of it stands already.
- **1, kept by default: BUILD SECOND.** Every such method may be kept; the engine keeps the dear ones, by their measured
  cost. No person writes or forgets a mark.
- **2, keyed by what it read: DO NOT BUILD.** It cannot save what it was meant for: `own_said` does read `path`, in one
  of its six terms, so no record of reads calls the seat unread. What it can find is now a table in `--time` instead.

## 3. Depend on the part read

WHAT. An answer is handed out as a view over its kept octets. Each field, entry and absence read through the view is
noted: (question, path to the part) saw (hash of the part). A trace holds those in place of the hash of the whole.

HOW IT FALLS OUT. `Saved<T>`, `SavedList` and `SavedMap` read an answer where it lies already, one item or one key at a
time (std-engine `encoding/answers.av`), and docs/2026_12_08_SAVED.md §2 has their members derived from the type. What is
missing: the wrapper owns the whole answer at once, and `EngineRead` names no part. A read gains `part: int`, the hash of
the path; 0 is the whole, so every trace of today is a trace of whole reads.

CHECKING. The whole's hash equal: every part holds, nothing opened — today's test, first and free. Moved: the new answer
is laid open and each noted part read again and compared: one probe and one hash a part. A key asked and not found is
noted as absence, so adding that very key moves the reader and adding any other does not.

COST. One read is 32 octets today; a part adds 8. Nothing is paid where the whole stands. The writer pays nothing: a
part's hash is taken when it is read, over its own octets, never for parts nobody reads. The one real cost is a reader
that walks a large answer: `n` parts for `n` items. So a walk (`for`, `length`, `.owned()`) notes the whole once, and a
trace that noted more than 64 parts of one answer notes the whole.

SAVED TODAY. All of `layer_entry`'s 64,943 answers worked again to no change, and the hand-written `layer_named` and
`layer_fills` questions that just replaced it: they are this, written by hand for one type.

SOUND IF every way out of a view notes. `@sealed` views with derived readers make it so; the self-audit (audit.av) works
a sample of held answers again and compares.

SOURCES. Selective memoization (Acar, Blelloch, Harper, POPL 2003): a result depends on the parts of its input the code
opened. Salsa's tracked structs and rustc's per-DefId queries do it per declared field; a noted path needs no declaration.

FIRST STEP. `layer_entry` alone answers a view; delete `layer_named` and `layer_fills`. Proven if one method added to
`AvraLowering` works out no more than it does with them (edit_kinds_spec, and the landing table's method row).

## 1. Kept by default

WHAT. On a type whose methods are questions (AvraPackage: 150 marked, 193 not, 9 of those with a seat that has no byte
form), `@questions` stands on the impl and no method carries a mark. The engine keeps what is worth keeping.

HOW IT DECIDES. A method starts THROUGH: its body runs in the asker's frame and what it reads is the asker's read. That
costs a load and a branch. A timed sampler (built with this task: the stack read each 10 ms of processor time) says which
methods the time is spent under; one whose time over its calls is more than KEEP is kept from the next build on. The table
of which are kept is an input of the build like any other, so two builds over one table keep alike.

COST OF KEEPING ONE ANSWER. Its question, its trace, its octets and the set of code it ran: 7.6 KB on average for that set
alone today (frontonce, 19,021 sets, 145 MB in wisp2). THAT is why not everything is kept: 193 more methods at the calls
the profile counts would write more than they save. Naming the set by a hash of included sets (frontonce's point 7) comes
first; it makes an answer worth keeping at a tenth of the work.

SAVED TODAY. `pieces`, without anyone knowing it was there. Not `own_said`, not `layer_entry`.

RISK. A method that runs THROUGH and later KEPT gives the same answer but not the same trace: the asker's reads change, so
each flip works its askers out once. A flip is therefore rare by rule: kept once, never let go but by hand.

SOURCES. Adapton (Hammer et al., PLDI 2014) and self-adjusting computation (Acar 2005) leave the placing of the kept
points to the writer and name it as their open cost; profile-guided memoization (Della Toffola et al., OOPSLA 2015) picks
them by measured time and hit rate, as here.

FIRST STEP. No engine change: `--time` names each unmarked method that took over a second under a question, and the
landing is refused where a new one appears. That is most of the good, and it shows whether the rest is wanted.

## 2. Keyed by what it read

What it would do: two asks that differ only in a seat the body never read share one answer. The engine learns what a body
read only by running it, and by then the work is spent; it must know the seat is unread BEFORE. Where a seat is read on one
branch alone (selective memoization's case) that is a second look-up on every ask, for all 216 questions. `own_said` is not
that case: its cure is one question a term, joined, which is ordinary and done.

INSTEAD, built: `--time` groups the questions of one query that were told the same by all they read and answered the same,
and shows the seat they differ in ("asked several ways").

## The law over all three

Whatever the cause, WORK IS PROPORTIONAL TO THE CHANGE. The landing table counts, for each kind of edit, the questions
worked again to the answer they had; one more than the build before is refused, naming the question.

# A kept test rests on what it opened

Asked first: `prior.sh test inputs opened case keying`: none. Read: docs' CASE_KEYING (key by the spec's reach and its whole
`tests/` directory), wisp/OWED.md 54-57, the branch `lane` of `~/.avra/test-lane/over2`.

**In one line:** most of this is written on `lane`, not landed; OWED.md describes the older message. One rule changes: a test
that starts a program is never kept, and says so.

## Written on `lane`, built by avra3 12-11, seen on four small tests only
1. A test's program notes each path it opens, asks about or lists (`std-test/src/c/reads.c` stands before the C library's
   `open`, `stat`, `lstat`, `access`, `fopen`, `opendir`). A fork of it notes into the same file.
2. `test_run` reads each noted path as `file_standing`, the store's own input: one that moves runs the test again, one that
   appears too, since an absent path is an answer as well.
3. Left out, as every process moves them: `/dev/`, the memory pool, the processes' budget.
4. Kept only where every case held.

## To change
| What the run did | Today on `lane` | Wanted |
|---|---|---|
| started a program | rests on the manifest and all of `tests/` | never kept: told, run every time |
| opened a socket | not noted | the same |
| noted nothing it should have (the note file is gone) | not kept | stays |

- `reads.c` notes `starts <program>` and `connects`; `test_run` keeps neither. The manifest-and-`tests/` walk goes: 25 lines less.
- The run says it: `12 passed, 3 unchanged, 2 run every time`, and `--why` nothing: the test's line names the program it starts.
- Of 184 spec files 5 name a verb that starts something, by a search of names: generators, build, refusal, llvm_load,
  staged_words. How many really do, the first whole run says.

## What it cannot see, said and not hidden
- A read made inside a shared library (libLLVM opening a file): the note stands before our own calls alone.
- The clock. Nearly every test asks the time for a directory's name, so noting it would keep none. A test whose verdict
  turns on it must be red or green the same way each run; one that fails is never kept.

## Agreed 12-11 and added
- The environment is noted as files are: `getenv` stands before the C library's, and each name asked is the input
  `environment(name)` of avra3's image.av, asked each process and kept by value. Left out by name, since the runner hands
  another each run: `AVRA_TEST_*` and `AVRA_JOBS`.
- Notes go into memory every fork shares, not a file written: a test that sets its file size to 0 was stopped by its own
  note (store_spec:679, red under avra3 alone for that).

## Shown by
1. A file a test reads, edited: that test runs, its neighbours stand. 2. A file that was absent, made: the same.
3. One that starts `cat`: runs each time, and the line names it. 4. One that failed: runs each time.
5. Nothing moved: no program is started. All five over `~/.avra/test-lane/kept`, then std-engine whole, twice.

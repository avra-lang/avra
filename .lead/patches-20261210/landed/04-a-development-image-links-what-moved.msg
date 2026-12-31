std-link: a development image is a standing file and what moved since

A development build lays the whole program once, as a library that stands, and links every unit moved since into a small one
beside it; the image starts them. The loader fills each moved unit's slots with its new body before the program starts, so one
fn has one address and its state one copy. An edit links the moved units alone.

- `@std/link`: `linked_image` makes an image of a typed `LinkKind`; `LaidReason` says why a standing file was laid again.
- What moved is whole each time, never a chain. Past 64 units the standing file is laid again by the process a build starts
  aside (`--lay-aside`), loaded once there, so macOS's first-run check runs whole on the very file that is used, only sooner;
  published by rename and only where nothing linked the image meanwhile.
- Every file is named by a print of its units, words, libraries and clang, so a wrong pair cannot load.
- `avra3 <package> link=whole` makes one file that stands alone: what is copied, shipped or compared. A development image
  copied elsewhere says so and exits 2. The image file itself names its standing file alone, so two images
  over one standing file are the same octets whatever moved beside them: a comparison is between `link=whole` builds. Generators' tools are linked whole.
- A C name two packages define is refused, both named, where the linker chose one in silence. A link that failed says all the
  linker said, so a misspelled C name is told by its name and by who calls it.
- A file is linked under its own name, in a directory of the process beside it (`linked_over`): the linker signs a file by
  the name it writes it under, and a draft's name held the process, so two builds of one program were two files. The case
  "one program linked whole by two processes" holds it.
- `--time` says which link ran and why a library was laid whole.
- `Engine.vouched` runs a fn for what it does; `vouched_answer` gives what it answers.
- The objects an image owes are worked out at once before it is asked (`objects_owed_ahead`), the largest module first.

The first development build after a landing, or in a tree with no standing file, lays the whole program as that file and waits
for it; the first run after it waits for macOS's check of the new file. The edits after it link what moved alone.

Not measured yet on the compiler, 8ac-k-link04 reports them: what that first build costs, an edit to the end of its first run,
and the memory the process aside holds (MEANING 225: past 1 GB it is mended next).

Prior: prior/e-lead1.md row 3: the Linux overlay of November linked an edit in 0.04 s; a library for each bucket of units was
refused there, its relinks 25 to 32% slower, so what moved is one file. Its rule that a standing file never goes on calling its
own old copy is the case "one body, many callers that stay". prior/g-branch3.md: a C symbol nobody asks for is dropped from a
program's table; none is looked up by its name here.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

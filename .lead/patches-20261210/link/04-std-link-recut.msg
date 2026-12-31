std-link: a development image is a standing file and what moved since

A development build lays the whole program once, as a library that stands, and links every unit moved since into a small one
beside it; the image starts them. The loader fills each moved unit's slots with its new body before the program starts, so one
fn has one address and its state one copy. An edit links the moved units alone and macOS judges that small file alone.

- `@std/link`: `linked_image` makes an image of a typed `LinkKind`; `LaidReason` says why a standing file was laid again.
- What moved is whole each time, never a chain. Past 64 units the standing file is laid again by the process a build starts
  aside (`--lay-aside`), loaded once there so the system's first-run check is done on that very file, published by rename and only where nothing linked the image meanwhile.
- Every file is named by a print of its units, words, libraries and clang, so a wrong pair cannot load.
- `avra3 <package> link=whole` makes one file that stands alone: what is copied, shipped or compared. A development image
  copied elsewhere says so and exits 2. Generators' tools are linked whole.

- `--time` says which link ran and why a library was laid whole.
- `Engine.vouched` runs a fn for what it does; `vouched_answer` gives what it answers.

Over the set at ab448ed364.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

The objects an image owes are worked out at once before it is asked (`objects_owed_ahead`): the check of a kept image asks what
it read in order, which made them one after another. The largest module goes first, and a process more is started only where
the instructions beside the largest pay for its start.

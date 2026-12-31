std-avra: a fn's code hash folds what its package's C compiles to

- What a package's C is made of is said once, by its objects: their files, the headers they read and the way its
  manifest has them compiled. A changed define moved nothing; a note in C moved every hash that reached it.
- The words its manifest links and the standing of each library file are folded beside them.
- How a package's C is built as its manifest says is one definition, `AvraPackage.c`, read by the link and by the hash.

Over fmt/02. A draft: neither compiled nor run.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

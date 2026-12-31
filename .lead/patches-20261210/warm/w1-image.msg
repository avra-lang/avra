avra3: the binary is a question, so a build of nothing changed works nothing out

`image(package)` answers where a program's binary stands. It reads what the link reads: the manifests through the
engine's file inputs, the environment's variables they name, each package's C and the runtime's, every file a `-l` may
be found as, clang, and the file the link itself left. A binary deleted, touched, replaced or written over is linked
again from the objects that stand; an edit that compiles alike links nothing. A stop (clang, a missing variable) is
asked again by the next build; a refusal of the source is kept.

@std/engine gains `file_standing` (which file stands at a place, however young), `Engine.left` (the file a question
wrote) and `kept_too` (a blob another question kept, held by this one).

The link runs in a minimal environment, with the clang @std/c finds.

Nothing changed, the compiler building itself: 7.0 to 7.9 s and 387 MB before, 0.13 s and 67 MB after. Every other
edit still pays the memory pass, the emission and the link (W2, W3).

Proven: the compiler built by this one builds itself byte for byte; 33 ways to leave a binary that should not stand
(deleted, touched, written over, a header, the environment, link words, a renamed or reverted file, another checkout,
another compiler), none of them kept. A small program: 53 ms of nothing changed, 107 ms where its binary is gone.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>

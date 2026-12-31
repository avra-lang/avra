std-avra, avra3: a build asks the units it reaches, each one answer, and an edit works again what it moved

The whole program was one answer: `recorded_program` gathered every unit, so any edit rebuilt all of it. It is gone.
`reached` walks from the entry over what each reached definition's piece names, and each unit is a question of its own
(`unit_place`, `unit_object`, `module_object`). A unit is named between stages by its id (`AvraUnitId`), never its text.

What moves what:
- `definition_texts` answers a definition's text without where it stands, so a line added above moves nothing below.
- `definition_refused` is a question a definition, `symbols_declared` and `packages_named` one a file: an edit asks
  what is refused of the definition it moved alone.
- `Calls` is filed by `program` alone, the walk that words a refusal.
- A definition nothing reaches is never lowered in the building process: a crash in one does not stop a build.

The compiler building itself, 4 cores, time and peak memory (edits-k1.out):
  nothing changed          56 ms    65 MB
  comment, leaf file      5.0 s   629 MB   (17.6 s before)
  body, leaf file         6.8 s   645 MB   (29.7 s before)
  signature, leaf file    8.8 s   817 MB   (27.4 s before)
  comment, library       21.1 s   2.5 GB
  body, library          59.6 s   2.4 GB
A program of 3 lines: one edit 106 ms, nothing changed 20 ms. Of 140 lines: 229 ms and 22 ms.

Left, and whose: settling the frontier (PAR), the link (LINK), `program_refused` at 3 s an edit and `code_hashes` (next).

Proven: the compiler built by this one builds itself byte for byte (81969cad940); 33 of 33 ways to leave a binary that
should not stand, none kept (red-k1.out). Five of their counts moved, since an edit now works more than one question:
a body edited, a second edited, its import, another way to emit, another compiler.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

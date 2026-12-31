std-avra: what another package's generators make is imported, and a call that cannot be read is refused

A module's files were its written ones alone, so a fn a derive wraps — every `@question` and `@input` — could not be
named from another package: its name stood hidden, its call lowered to nothing, and the statement around it left the
program without a word. So did a call of a name no module declares, imported from a module that generates.

- `module_surfaces` reads each companion beside the file it is made of.
- An import is judged against everything the module declares once its generators ran; before, a module that generates
  was never judged.
- A call whose callee cannot be read is refused as what follows (`AvraCause.Follows`): said only where nothing else is,
  so one mistake is said once and none passes unsaid.

Witness: generated_spec — a wrapped fn, a made fn, a name nothing declares, a private one, each across packages. Before:
a program printing "7 41 42" printed nothing.

Red-teamed on the built compiler: ten ways a name goes missing (type, const, fn, method, module, package, private, in a list,
a `match` and alone), each refused; one, in a module of the same package that generates, by the last rule alone.

Proven over an empty store (MBP, avra2): lowers 194, types 236, package 47, imports 14, typed_items_adversarial 13, all
passing; generated_spec 50 of 53, the three its own new expectations, spelled since as that run answered them.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>

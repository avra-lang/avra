avra3: `check` judges a package by the questions a build asks

`avra3 check [<package>] [--baseline <file> [--prune]]` says what a package is refused, where it stands, and the idioms its
files hold. Each definition, file and law is asked as a build asks it, so what one worked out the other finds standing.

- The compiler's idioms are questions a file, written as forms of the language with holes: `($x:postfix.f())` is read as
  `(x.f())` is, a hole that names a rule standing for the one token that may be all of it.
- Held to a baseline, a site it does not list is refused. A site is the idiom, the file and its line of code, never a line
  number; `--prune` drops one only where the check looked for it and did not find it.
- What the idioms found in std packages is mended: a pick by `when`, a list grouped once, a buffer held alone as it grows.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

avra3 fmt: canonical text, printed from the grammar

The printer is read off a language's rules: their brackets, separators, chains, tiers and bodies say where a line breaks
and what stands between two tokens. A language adds two words: `tight` on a rule, `flat` on an operator tier. One pass
up the tree and one down, linear in the source, with every comment and blank line kept.

`avra3 fmt (--check | --write) [<path>…]` asks `formatted(file)`, a fold of its items' texts, so an edit prints one item
again. An item's text is read again before it is taken: where it gives back another tree, word or comment, the file is
refused and left as it stands.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

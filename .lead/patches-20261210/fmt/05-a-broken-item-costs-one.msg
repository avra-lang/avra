std-syntax, std-avra: a broken item costs one item

Where the items of a file are cut depended on the parse: each broken item read the rest of the file again, so 60 broken
fns took 31.4 s and 1,501 MB. The cut now asks no parse (`reached`), a broken item is read to where its own text ends,
and a const with no type is typed from its own item. 15, 30 and 60 broken fns: 19, 21 and 28 MB, the 60 in 1.28 s.

An unclosed brace still takes what follows it: avra-8sb5.10.312.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

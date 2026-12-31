std-avra: two files whose fns wait on each other answer an edit as a fresh build does

Two cases over two files on one cycle, each turn asked of one engine and of a process each: a wait taken from the fn
asked first, and a fn edited to call back the one that waits.

Both pass on the engine before least cycles were mended too: they hold the program's level, and the engine's own specs
hold the fault.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

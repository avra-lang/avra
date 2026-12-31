std-engine, std-avra, avra3: a tool's build says which inputs it asked, and its maker asks those same ones

- `frontier_inputs` reads, of the frontier a build kept, the key of each input it asked and where each package lay. The maker
  asks them by those keys, so its own answer moves when one of them does, and by no list of files written by hand.
- An input that was absent, a build that was refused, and a package lying elsewhere on another checkout are each asked alike.
- `tool_print`, which named files by what a tool was thought to read, is gone.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

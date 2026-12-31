std-avra: a fn's code hash folds the C that answers it, whichever package holds it

A fn's code hash folded the C of its own package and not of the one that declares the extern fn it calls: an edit to a
library's C left its callers' hashes standing. It folds, for each package whose C may answer what it calls, every C file and
the manifest's `include` and `defines`. (avra-8sb5.10.305)

Which packages leave a C name to the host is one answer a program, a map the units' names are looked up in, so no unit walks the
packages reached.

Cut from META's meta/12, its words and its spec case.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

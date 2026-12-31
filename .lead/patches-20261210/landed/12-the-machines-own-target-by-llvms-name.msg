std-native: the machine's own target is loaded by the name LLVM gives it, so an Intel Mac links

The list of LLVM fns loaded by name held AArch64's four start-up fns, whatever the machine: on x86_64 the link found no X86 one.
They are named by LLVM's own configuration now, so each machine asks for its own. The spec reads the names from the loader's
object, since its source no longer spells them.

prior: none (.lead/prior.sh: target llvm; target triple).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

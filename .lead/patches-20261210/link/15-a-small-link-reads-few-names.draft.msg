std-link: what moved is linked against the few names its program takes

A development edit links one small file beside the standing one, and half of that link was the linker reading the system's
list of every name each library has. The standing file itself says which names it takes of which library: it is read once, as
it is laid, into one text stub a library, kept in the store beside the link's own. Every edit after is linked against those.

What is written is the same, octet for octet, as against the whole libraries (the same objects linked by hand both ways). A
name the program never took stands in no stub: the link is then made again against the whole, so it is found there, or is
refused in the same words as before. Until the image is laid again such a program links twice an edit.

The system's libraries changing under it, by an update of macOS or another SDK: a stub says the names and versions the
standing file was linked with, and that file depends on the same ones, so what moved asks nothing of the system its standing
file does not. Where the command-line tools themselves moved, `around` moves and all of it is laid again, stubs included.

TIMES

@std/link's `linked`: which library a stub is of and which of four names it holds, told from the source; a name taken for the
first time is found and the program runs.

prior: none (.lead/prior.sh: libSystem stub tbd); b-docs2 row 7 has `dynamic_lookup`, which leaves a misspelled name to fail
at the run: not taken.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

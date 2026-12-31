runtime: the user's directory is told from the user's id, never asked of macOS

A forked child that started a program settled the memory pool first, and with it asked macOS for the user's directory. macOS
writes to its log as it answers, and the log's settings are a mapped file a forked child is not handed: the child ended by
signal 11 on the Intel Mac, every report naming confstr under pool_settled. The directory is `/run/user/<uid>` where that is
ours, else `/tmp/avra-<uid>`, by one function on both systems, so no child can end there whatever its parent did first.

/tmp is everyone's, so after the mkdir the directory is opened with no link followed and must be ours, 0700: else this
process holds no pool. macOS sweeps from /tmp what nothing used for three days: a held slot's file is marked as used each time
its holder or another process asks the pool, and a holder whose file was swept all the same takes another as it next asks. One
that asks nothing for three days, while nobody else does, is not counted until it asks.

A compiler built before this still finds its pool in macOS's directory, so it and a newer one each count the memory as theirs.
That lasts as long as an older compiler runs: until the builder and each lane's avra2 are built from this.

runtime/tests/pool_dir_test.c: confstr ends the test, and a forked child takes its slot; a directory that is a link, another
user's or open to others is refused; a swept slot is taken again. The fault was not reproduced alone: 0 children of 2,000
ended in a loop of forks from one parent, 0 of 4,000 from 800 parents, the log's readers coming and going.

@std/c's header_spec, where it was seen, on the Intel Mac with this runtime in avra2 and in the spec's own program, the system's log
read beside: 30 turns green, 6 of 6 cases each, no signal 11, no report naming pool_settled. Three more were ended by the
machine's limit on room and were run again. `confstr` is not among that avra2's names.

prior: none (.lead/prior.sh: tmp directory user pool; run user tmp avra uid; pool directory).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

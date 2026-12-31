avra3, std-engine: `--collect` ends with the store at rest, or says who keeps it from that

A build starts the store's clean-up aside and ends. `avra3 --collect` said "running in another process" and ended with 0 while
the store was still moving, so nothing could read its size after a build. It now waits for the job another process runs, ten
minutes at most, and runs what is still owed: 0 says the store is at rest. Where a process that runs no job holds it back (a
hold), where the job runs on, or where no store stands, it says so at once and ends with 1.

The job writes its process's number in the file it locks, which is how a job is told from a hold. It is asked for by the
store's directory, before the store is opened: one that stands open keeps a compaction from standing alone.

Over 08. Spec: compaction_spec, "the store's own job is one holder's".

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

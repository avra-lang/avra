std-engine: a segment is opened to be read, and written only through the descriptor that made it

Every segment was opened read-write, also one only read. macOS expands a compressed file whole as it is opened for
writing, whatever is written, so each build undid the compression of what it read: a file of 32 blocks is 3,520 after
such an open, and 32 after one to read.

A segment is opened to be read. `segment_written_fd` answers the descriptor this process made it with, and -1 where that
was let go or was made before a fork, so no reopened one reaches a write. A dead writer's torn tail, the one write that
went through a reopened descriptor, is cut by the segment's path. Files only locked are opened to be read too: a lock is
a `flock`, which asks for no more. What is written stays open for writing: a segment being made, a lease, the job's file.

A directory opens to be read, where it was refused for writing, and a sweep took it for an empty segment and let go of
what is kept. `segment_opened`, which both opens go through, asks the descriptor and refuses what is no file.

Proof: the store, compaction and beside specs; over the old C the compressed case alone is red. The worlds use a memory
store, so they say nothing of this.

prior: none (segment compressed open, O_RDWR, afsctool, read-only)

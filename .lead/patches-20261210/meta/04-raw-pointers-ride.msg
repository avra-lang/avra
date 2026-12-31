std-native: an owner stands until the last read of whatever carries a raw pointer out of it

A raw pointer a C row answers rode its owner only while read directly. Stored in a box, yielded by a region, answered by a
fn, or kept by a callee, the link was lost: the owner was released and the pointer read freed memory, with nothing said.

The link is one rule now, `rides.av`: what each instruction makes ride what, exhaustive over `Ins`. The pass reads it
wherever it asks when an owner dies, whether it may move, and whether a borrow outlives what it was read from. A body none of
whose registers is laid a raw pointer is read no further.

PROVEN: rides_spec, 16 cases; 9 fail without the change.
OWED: avra3 built with it, PAR's case, the counts in building small.

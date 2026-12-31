std-engine, avra3: a compaction looks at the disk before it writes, and one that stood back is not begun again at once

- It writes nothing beside the store while another store stands open, and nothing where what it would write and 1.5 GB
  more do not fit: it stands back, saying how much it wants. It wrote 3 GB first, waited five minutes, and gave up.
- One that gives up deletes what it staged. The next job already deletes what a writer that is gone left.
- Why it stood back is kept: the next build's job marks nothing until there is that room, or it stands alone, or, where a
  record could not be read, an hour has passed.
- What the store holds counts its tiers.

Cases in compaction_spec: crowded, short, unread, begun again, given up.

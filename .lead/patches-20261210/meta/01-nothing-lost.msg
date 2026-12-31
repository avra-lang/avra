std-engine, std-c, avra3: a store loses nothing a build or a kept frontier holds, and no build waits for a sweep

NOT YET PROVEN on a real build: the proof runs on the MBP (meta-s18.out).

A store's clean-up marked for minutes, then unlinked the file of every blob its table did not know: what builds wrote
while it marked was lost, and every later build over that store failed for good ("the store holds no object").

THE LAW, in std_engine_store.c's header: nothing is let go while another store stands open. Marking, writing again what
is kept and the new index are done beside builds. What goes, goes in holds: each takes `standing` by a try that waits
for nobody, looks that no segment was made or grew since the last mark, lets go of sixteen things at most, and shares it
again. A build that wrote in between is marked before anything more goes.

- A frontier tells the blobs its answers kept, so another build's trace list can hide none of them.
- A trace holds only while the store holds every blob it names; a blob missed lets go of every answer naming a lost one,
  and is made again (`placed`, `asked_while_lost`). @std/c places an object where its file is needed.
- A sweep that cannot write again what it keeps, or cannot read a segment, lets go of nothing.
- The name list is added to in turn, so two programs named first at once are both kept.
- `avra3 --verify` counts the blobs whose file is gone and the files no record names.

The gate a placing build waited on for a whole sweep is gone.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>

# Review of the combined set (12-10 14:30), by reading; each checked against the code by the lead
| # | What | Where | Who | Before landing |
|---|---|---|---|---|
| 1 | WRONG: an object is named without the runtime's C (avra_box.h, avra_hot.c) or the LLVM linked, so a compiler with another layout reuses it | avra3 objects.av `emission`, `module_object` | WARM | yes |
| 2 | LOSS: a failure to compile an object is kept for good: `made?` after `vouched` | objects.av `unit_object` | WARM | yes |
| 3 | LOSS: an object the store lost wedges the build: `home_objects` names objects and never holds them | objects.av `home_objects`, engine.av `lost_let_go` | WARM | yes |
| 4 | WRONG, rare: an answer held aside is in neither `held` nor `gone` of a delta, so the base's old one comes back | frontier.av `delta` | META | yes |
| 5 | SLOW: a warm edit's objects are compiled one after another: `worked_ahead` hands out only what was never worked out | parallel.av, objects.av `objects_ahead` | WARM | yes |
| 6 | SLOW: one fn added asks every caller again: `definers` read whole, a definer named by its index in the file | std-avra package.av, reached.av | WARM | next set |
| 7 | QUALITY: what a program reaches is walked twice, and which instance is chosen in three places | reached.av, package.av | WARM | next set |
| 8 | QUALITY: recording half removed (`records = "ran"`, ran.av, std_engine_ran.c); names as text where AvraUnitId exists | avra3 avra.toml, std-engine, code_hash.av | WARM | next set |

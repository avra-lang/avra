std-avra: a generator's answer is asked again when any package its imports reach moves

WITHDRAWN: on 316f497b0dd alone avra2 crashes lowering `AvraPackage.asks` — generated_spec 29 failures, typed_items_adversarial 1,
lowers_spec 15; without this patch the first two pass whole. Cause not known. Not to land again until generated,
typed_items_adversarial, lowers, types and package specs all pass on the landing tree.

What it was first judged by, over 16 + 01 and by one spec alone: generated_spec without the fix "0 asked | 0 asked | 0 asked", with it
"1 asked | 0 asked | 0 asked"; 50 of 50 pass. The patch applies alone too, but has only been RUN over 16 + 01.

What a generator made was kept by its own package's files and `@std.meta`'s, so a helper changed in a package it
imports left every answer standing, worked out by code that is gone. `makers_read` now reads `linked_print`: every
package a tool over the generator links, read of written files alone, tests apart. A cycle cannot form: it never asks
what a generator makes.

COST, until `image(entry)` is the read: an edit anywhere in that closure asks again every ask of those generators,
though the code they reach did not move. `image` cuts that off exactly.

Spec: a package reached through another moves -> 1 asked; its test
moves -> 0; nothing moves -> 0.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>

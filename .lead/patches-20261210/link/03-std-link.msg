std-link: a development image is the standing one patched, a release is always linked whole

On 6a6f04ccbc4. Replaces 02, which must not land: an exception crossing a patched body crashed the unwinder. Two causes, both
fixed: a landing-pad reference added the word the assembler leaves in place, which linkers ignore; and two unwind rows could
stand apart, where a reader takes the gap for the end of the rows.

Checked with the compiler ff165eb7 on the MBP: 18 cases made as expected, signed and well formed; 6 first patches hold the
same octets as a second implementation's. All 59 images those cases make run natively on arm64 with the output wanted, the
two that unwind through a patched body among them. patched.av now also has dwarfdump read every unwind row: by hand it refuses
the two faulty images and takes all 59 of these.

The API a watcher calls: `linked_image(LinkAsk { kind, at, units, around }, whole)`; `LinkKind` is in the question's arguments,
so a patched image and a whole one never share an answer. `left(at)` is the caller's to say.

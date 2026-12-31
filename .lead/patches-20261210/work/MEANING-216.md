216. **Avra's grammar stands in the package of the checker (12-11, WORK).** `avra.av` needs `@std/syntax` alone, but stands in `@std/avra`, so the tool
   that writes its parser places 23 packages where 15 would do, 206 library files where 95 would, and any edit of `@std/avra` is read by that tool. A
   package of its own ends both. Moving it early is on record as costing builds of 4 to 5 minutes, while `@std/build` still reads `@std/avrac`. FIRES:
   `@std/build` drops its bridge to `@std/avrac`.

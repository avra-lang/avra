212. **A box of these n values is many instructions, not one (12-10, WORK).** Every record, enum payload, closure, `dyn` box and cell is laid by `filled_box`
   (std-avra lowers.av) from values already lowered, and comes out as a make and one push a cell; a list literal pushes each element as it is lowered. One
   instruction, `Ins.Box(dst, elems)`, would say it whole: a list literal would lower its elements first, so a failing element releases plain values and no box is
   ever half filled. It costs an arm in each match over `Ins` (six in std-ir, one each in memory, rides, llvm, llvm_emit, and six files of std-avrac while it
   lives). Measured: pushes are 1,099 of 22,789 instructions in 600 of the compiler's modules, so it is for the shape, not the speed. FIRES: the next one who
   opens `filled_box` or a list literal's lowering.

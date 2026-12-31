213. **A cross build works its consts out on the program's first use (12-10, WARM).** The const slice (branch `consts-laid`, not landed) works a const
   out by running its code while building, so that code must be this machine's. For another target each const is still worked out once a process, as
   all are today, and `--time` owes a line of how many. FIRES: the const slice has landed, and avra3 builds for a target that is not the machine it runs on.
214. **A const holding a map keyed by words, a record, an enum or a list is worked out as the program runs (12-10, WARM).** The const slice lays a map
   as data where its keys are text alone. A key hashed by the program's own code would tie the laid bytes to that code. FIRES: the const slice has
   landed, and a const of ours with such a map costs 0.5 ms at start.
215. **No word asks that a const be worked out late (12-10, WARM).** Under the const slice a const that takes over 60 s, 100 G instructions or 256 MB
   stops the build, and the refusal's help names a `once fn`. A word of its own would be a second spelling of that. FIRES: a program wants a const
   worked out where it runs, and a `once fn` will not do.

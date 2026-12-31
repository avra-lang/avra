221. **The hashes of one large cycle cost its size squared (12-11, WORK).** `code_hash.av` folds a cycle's units again until no two that differ read
   alike, up to as many rounds as it has units. Measured on rings whose fns are alike but for one: 250 units 17 ms, 500 67 ms, 1,000 266 ms, 2,000
   1,043 ms; a chain of 20,000 takes 5 ms. Splitting the units into classes and splitting again only what a split touches (Paige and Tarjan's
   partition refinement) is the known answer, near linear. FIRES: a program holds a cycle of over 600 units, where the rounds pass 100 ms.

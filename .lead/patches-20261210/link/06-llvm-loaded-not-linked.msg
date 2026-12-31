std-native: LLVM is loaded by the first call into it, as its makers optimized it

The static archives Homebrew ships hold unoptimized code; its shared library, the same version, is optimized, and writes the
same octets. Each fn of LLVM's stands here under its own name (`llvm_load.c`) and goes on to where the library holds it, so a
build that emits nothing never loads it. An object's emitter is named by the headers' version, answered without loading, and a
library of another is refused when it is loaded. The spec holds the fns listed to those the C asks for, both ways, on every
platform's code.

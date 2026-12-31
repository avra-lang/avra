#!/bin/sh
# generate.sh <dir> <n>: a program of n definitions, ten a file and ten files a directory, so only the program grows. Each
# definition is generic, walks its list and calls the one before it in its file; each file's first calls nothing.
D=${1:?}; N=${2:?}; mkdir -p "$D/src"
printf '[package]\nname = "scaled"\nversion = "0.0.1"\n\n[bin]\nname = "scaled"\npath = "src/main.av"\n' > "$D/avra.toml"
awk -v n="$N" -v d="$D/src" 'BEGIN {
  files = n / 10
  for (f = 0; f < files; f++) {
    g = int(f / 10); dir = d "/group" g; if (f % 10 == 0) system("mkdir -p " dir)
    out = dir "/part" f ".av"
    printf "type Shape%d = { side: int, name: string }\n\n", f > out
    printf "fn f%d<T>(xs: List<T>) -> int { xs.length }\n\n", f*10 > out
    for (i = f*10+1; i < f*10+9; i++) printf "fn f%d<T>(xs: List<T>) -> int { [x for x in xs].length + f%d(xs) }\n\n", i, i-1 > out
    printf "export fn part%d() -> int { f%d([1, 2, 3]) + Shape%d { side: %d, name: \"s\" }.side }\n", f, f*10+8, f, f > out
    close(out)
    uses = uses sprintf("use group%d.part%d.{part%d}\n", g, f, f); sum = sum (f ? " +\n    " : "") sprintf("part%d()", f)
  }
  print uses "\nlet total = " sum "\nprintln(\"${total}\")" > (d "/main.av")
  close(d "/main.av")
}'

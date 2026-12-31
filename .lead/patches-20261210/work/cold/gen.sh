# gen.sh <dir> <n>: one type with n kept questions, so its file's companion holds n made methods
D=$1; N=$2; mkdir -p $D/src; printf '[package]\nname = "asks"\nversion = "0.0.1"\n\n[bin]\nname = "asks"\npath = "src/main.av"\n' > $D/avra.toml
{ echo 'use @std.engine.encoding.{Encoded}'; echo 'use @std.engine.marks.{question}'; echo; echo '@Encoded'; echo 'type Held = { of: int }'; echo; echo 'impl Held {'
i=0; while [ $i -lt $N ]; do printf '    @question\n    fn asked%d(n: int) -> int { self.of + n + %d }\n\n' $i $i; i=$((i+1)); done; echo '}'; echo; echo 'println("${Held { of: 1 }.asked0(1)}")'; } > $D/src/main.av

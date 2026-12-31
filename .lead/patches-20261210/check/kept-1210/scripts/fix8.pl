sub ed { my($f,@p)=@_; local $/; open F,"<",$f or die $f; my $t=<F>; close F; while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; die "$n in $f: $a" unless $n==1; $t=~s/\Q$a\E/$b/; } open F,">",$f; print F $t; close F }
my $p="std-avra/src/package.av"; my $t="std-avra/src/types.av";
ed($t,
"as `names` reads the packages.
export fn placed_in(s: AvraSurface, names: AvraNaming) -> AvraSurface {",
"as `names` reads the packages. Where `written` is given, of its directory's names those alone and the ones it declares:
/// a name come or gone beside it moves no file that never writes it.
export fn placed_in(s: AvraSurface, names: AvraNaming, written: List<string>? = null) -> AvraSurface {",
"    let own = [AvraPlacing { local: n, name: n, home: h } for n, at in homed(home.package) for h in [at.find((x) -> x.dir == home.dir && (x.file == null || x.file == home.file))] if h != null]",
"    let beside = homed(home.package)
    let seen = if written == null {
        beside.keys()
    } else {
        written!
            .concat([n! for f in s.faces for n in [f.declared.name] if n != null])
            .distinct()
    }
    let own = [AvraPlacing { local: n, name: n, home: h } for n in seen for h in [(beside.get(n) ?? []).find((x) -> x.dir == home.dir && (x.file == null || x.file == home.file))] if h != null]",
"/// What each trait the surfaces declare says of its members, by the trait's name.",
"/// What each trait the surfaces declare says of its members, by the trait's name: each type named as the trait's own file
/// names it, its type parameters aside.",
"            mut ms: Map<string, AvraTypeMember> = {}
            for m in f.members { ms.set(m.name, m) }",
"            mut ms: Map<string, AvraTypeMember> = {}
            mut renamed = s.renamed
            for p in f.params { renamed.remove(p) }
            for m in f.members { ms.set(m.name, spelled_member(m, renamed)) }");
ed($p,
"    fn placed(file: AvraSourceFile) -> AvraSurface { self.placing(self.marked(file), parts_at(file.path())) }",
"    fn placed(file: AvraSourceFile) -> AvraSurface { placed_in(self.marked(file), self.naming(parts_at(file.path())), self.names_written(file)) }

    /// Each name the file `file` may write, once: it stands where an edit writes no name the file did not.
    \@question
    fn names_written(file: AvraSourceFile) -> List<string> {
        self.item_texts(file, self.words(file)).values().flat_map((t) -> self.item_names(t)).distinct()
    }

    /// Each name the item text `text` may write, once, kept by its text.
    \@question
    fn item_names(text: string) -> List<string> { names_in(text) }",
"    fn named(n: string, parts: List<AvraPart>) -> List<AvraSurface> { [faced(self.placed(a.file), a.at) for a in self.by_name(parts).get(n) ?? []] }",
"    fn named(n: string, parts: List<AvraPart>) -> List<AvraSurface> { [faced(self.placed(a.file), a.at) for a in self.faces_named(n, parts)] }

    /// Where the name `n` is declared in the files of the parts `parts`: one answer a name, so a name come or gone moves
    /// what reads that name alone.
    \@question
    fn faces_named(n: string, parts: List<AvraPart>) -> List<AvraFaceAt> { self.by_name(parts).get(n) ?? [] }",
"        let declaring = (self.by_name(parts).get(name) ?? []).map(it.file)",
"        let declaring = self.faces_named(name, parts).map(it.file)");
open F,">>","std-avra/src/names.av"; print F '
/// Each name the source `text` may write, once: every run of the bytes a name is made of, and each part of one between
/// its `$`s — wherever it stands, a text\'s holes among them, so it never misses one.
export fn names_in(text: string) -> List<string> {
    let b = text.bytes()
    mut out: Map<string, bool> = {}
    mut from = 0
    for i in 0..b.length + 1 {
        if i < b.length && name_byte(b.at(i)) { continue }
        if i > from {
            let run = text.substring(from, i)
            out.set(run, true)
            if run.contains("\$") { for part in run.split("\$") { out.set(part, true) } }
        }
        from = i + 1
    }
    out.keys()
}

/// Whether `b` is a byte of a name: a letter, a digit, `_`, the `$` a moved name holds, or any byte past ASCII.
fn name_byte(b: int) -> bool {
    b >= 97 && b <= 122 || b >= 65 && b <= 90 || b >= 48 && b <= 57 || b == 95 || b == 36 || b > 127
}
'; close F;

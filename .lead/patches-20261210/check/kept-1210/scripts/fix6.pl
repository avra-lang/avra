sub ed { my($f,@p)=@_; local $/; open F,"<",$f or die $f; my $t=<F>; close F; while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; die "$n in $f: $a" unless $n==1; $t=~s/\Q$a\E/$b/; } open F,">",$f; print F $t; close F }
ed("std-syntax/src/items.av","export type SyntaxItem = {","\@Encoded\nexport type SyntaxItem = {");
ed("std-avra/src/package.av",
"    fn pieces_with(file: AvraSourceFile, words: List<string>) -> List<SyntaxPiece> {
        AVRA.read_items(self.text(file), words, (t) -> self.item_tree(t, words))
    }",
"    fn pieces_with(file: AvraSourceFile, words: List<string>) -> List<SyntaxPiece> {
        let text = self.text(file)
        self
            .cuts(file, words)
            .map((c) -> SyntaxPiece { item: c, tree: self.item_tree(text.substring(c.from, c.to), words) })
    }

    /// Where each item of the file `file` stands, read with the block words `words`: the file cut once, whoever reads its
    /// items.
    \@question
    fn cuts(file: AvraSourceFile, words: List<string>) -> List<SyntaxItem> {
        AVRA.read_items(self.text(file), words, (t) -> self.item_tree(t, words)).map(it.item)
    }",
"        let pieces = self.pieces_with(file, words)
        if pieces.is_empty() { return {0: text} }
        mut out: Map<int, string> = {}
        for p in pieces { out.set(p.item.from, text.substring(p.item.from, p.item.to)) }",
"        let cuts = self.cuts(file, words)
        if cuts.is_empty() { return {0: text} }
        mut out: Map<int, string> = {}
        for c in cuts { out.set(c.from, text.substring(c.from, c.to)) }");
open F,"<","std-avra/src/generated.av"; local $/; my $t=<F>; close F;
$t =~ s{            \.map\(\(p\) -> AvraPackage \{ name: p \}\.written_types\(\)\)\n        let text_of = \(n: string\) -> tables\.find_map\(it\.get\(n\)\)\n}{            .map((p) -> AvraPackage { name: p })\n        let text_of = (n: string) -> tables.find_map((p) -> if p.written_types().has(n) { p.written_type(n) } else { null })\n} or die 1;
$t =~ s{    /// Each type or enum this package's written files declare, by name: its text.*?\n    \}\n(?=\n    /// Whether every generator the file)}{    /// The file declaring each type or enum this package's written files declare, by name: the last where several do. It
    /// stands where no such name comes or goes. A companion is never read.
    \@question
    fn written_types() -> Map<string, AvraSourceFile> {
        mut out: Map<string, AvraSourceFile> = {}
        for p in self.listed() { for n in self.types_named(p) { out.set(n, p) } }
        out
    }

    /// The name of each type or enum the file `file` declares.
    \@question
    fn types_named(file: AvraSourceFile) -> List<string> {
        [i.face.declared.name! for i in self.read(file).items if declares_type(i.face.declared.kind) && i.face.declared.name != null]
    }

    /// The type or enum this package's written files declare as `name`: its text, beside the module it is declared in; none
    /// where none does.
    \@question
    fn written_type(name: string) -> AvraSited? {
        let file? = self.written_types().get(name) else { return null }
        let spans = [i.span for i in self.read(file).items if declares_type(i.face.declared.kind) && i.face.declared.name == name]
        let at? = spans.last() else { return null }
        let text = self.text(file).substring(at.from, at.to)
        AvraSited { text: text, home: self.declared_home(file), keys: self.site_keys(file, text) }
    }
}s or die 2;
open F,">","std-avra/src/generated.av"; print F $t; close F;

undef $/; sub r { my($f)=@_; open F,$f or die $f; my $x=<F>; close F; $x } sub w { my($f,$x)=@_; open F,">$f.new"; print F $x; close F; rename "$f.new",$f }
sub s1 { my($a,$b)=@_; my $c=()=/\Q$a\E/g; die "$c: $a" unless $c==1; s/\Q$a\E/$b/ }
$_=r("std-syntax/src/green.av");
s1("    /// The kind a template's hole is: past the error.\n","    /// It with the node `e` read as one of the rule `rule`, holding what it holds.
    fn read_as(e: int, rule: SyntaxRuleId) -> SyntaxTree {
        mut cells = self.cells
        cells[e] = cell(self.rules_from + rule, self.size(e))
        self with { cells: cells }
    }

    /// The kind a template's hole is: past the error.\n");
w("std-syntax/src/green.av",$_);
$_=r("std-avra/src/items.av");
s1("/// The top-level statements of the tree `t`.\n","/// What a file's context says of the words it reads: the block words, after each of which a `{` opens a body another
/// language reads, and the components whose instances make declarations, so one at a file's top is a declaration itself.
\@Encoded
export type AvraFileWords = { blocks: List<string>, makers: List<string> = [] }

/// `text` parsed with the words `words`: an instance at its top of a component that makes declarations is a declaration,
/// exported or not.
export fn parsed_words(text: string, words: AvraFileWords) -> SyntaxTree {
    let t = parsed_with(text, words.blocks)
    if words.makers.is_empty() { return t }
    [p!.at for s in statements(t) for p in [s.plain()] for i in [p?.instance()] if i?.bound() != null && words.makers.contains(i!.name() ?? \"\")]
        .fold(t, (out, e) -> out.read_as(e, AVRA.names.index_of(\"decl\")))
}

/// The top-level statements of the tree `t`.\n");
s1("use avra.{\n    AvraDecl,","use avra.{\n    AVRA,\n    AvraDecl,");
w("std-avra/src/items.av",$_);
$_=r("std-avra/src/package.av");
s/\bwords: List<string>\)/words: AvraFileWords)/g;
s1("{ parsed_with(text, words) }","{ parsed_words(text, words) }");
s1("    parsed_with,\n","");
s1("        let words = imported.concat(grammars_declared(text))\n        AVRA.read_by_items(text, words, ","        AVRA.read_by_items(text, words.blocks, ");
s1("        let words = grammars_declared(self.text(file))\n","        let words = AvraFileWords { blocks: grammars_declared(self.text(file)) }\n");
s1("AVRA.read_items(self.text(file), words, ","AVRA.read_items(self.text(file), words.blocks, ");
my $n=()=/texts\.join\("\\n"\), words, /g; die unless $n==2; s/texts\.join\("\\n"\), words, /texts.join("\\n"), words.blocks, /g;
s1("    /// The file `file` parsed item by item, `imported` the block words its imports give it: each item kept by its text.
    fn by_items(file: AvraSourceFile, imported: List<string>) -> SyntaxTree {","    /// The file `file` parsed item by item with the words `words`: each item kept by its text.
    fn by_items(file: AvraSourceFile, words: AvraFileWords) -> SyntaxTree {");
s1("{ self.by_items(file, []) }","{ self.by_items(file, AvraFileWords { blocks: grammars_declared(self.text(file)) }) }");
s1("        let imported = self.imported_words(file)
        if imported.is_empty() { self.head_tree(file) } else { self.by_items(file, imported) }","        let words = self.words(file)
        if self.imported_words(file).is_empty() && words.makers.is_empty() { self.head_tree(file) } else { self.by_items(file, words) }");
s1("    /// The block words the file `file` reads: those it imports, and those it declares.
    \@question
    fn words(file: AvraSourceFile) -> List<string> { self.imported_words(file).concat(grammars_declared(self.text(file))) }","    /// The words the file `file` reads: the block words it imports and those it declares, and each component it sees
    /// whose instances make declarations.
    \@question
    fn words(file: AvraSourceFile) -> AvraFileWords {
        AvraFileWords {
            blocks: self.imported_words(file).concat(grammars_declared(self.text(file))),
            makers: self.makers_seen(file),
        }
    }

    /// Each component the file `file` sees whose instances make declarations, as the file names it: one of its
    /// directory, or one an import of it brings.
    fn makers_seen(file: AvraSourceFile) -> List<string> {
        [n for f in self.head(file) for i in [f.import] if i != null for n in f.brings if AvraPackage { name: i!.package ?? self.name }.makers().contains(i!.original(n))]
            .concat(self.makers_in(module_dir(file.path(), self.listing().root)))
            .distinct()
    }

    /// Each component this package declares whose instances make declarations.
    \@question
    fn makers() -> List<string> { self.listed().flat_map(self.makers_of) }

    /// Each of those a file standing in the directory `dir` declares.
    \@question
    fn makers_in(dir: string) -> List<string> {
        let root = self.listing().root
        self.listed().filter(module_dir(it.path(), root) == dir).flat_map(self.makers_of)
    }

    /// Each of those the file `file` declares.
    \@question
    fn makers_of(file: AvraSourceFile) -> List<string> {
        [n! for f in self.head(file) if f.makes_declarations() for n in [f.declared.name] if n != null]
    }");
# apart
s1("    fn homes(parts: List<AvraPart>) -> Map<string, List<AvraHome>> { name_homes(self.files_in(parts).map((f) -> self.marked(f) with { apart: self.apart(f) })) }","    fn homes(parts: List<AvraPart>) -> Map<string, List<AvraHome>> {
        let files = self.files_in(parts)
        let surfaces = files.map(self.marked)
        let root = self.listing().root
        mut keepers: Map<string, List<AvraSourceFile>> = {}
        for i, s in surfaces {
            let module = module_of(files[i].path(), root)
            for n in private_names(s) {
                let at = \"\${module} \${n}\"
                keepers.set(at, (keepers.get(at) ?? []).concat([files[i].origin()]).distinct())
            }
        }
        name_homes(
            surfaces
                .map(
                    (s, i) -> s with { apart: private_names(s)
                        .filter((n) -> (keepers.get(\"\${module_of(files[i].path(), root)} \${n}\") ?? []).length > 1) },
                ),
        )
    }");
s1("    fn private(file: AvraSourceFile) -> List<string> {
        [f.declared.name! for f in self.surface(file).faces if !f.exported && f.declared.name != null && f.declared.kind.homed()]
    }","    fn private(file: AvraSourceFile) -> List<string> { private_names(self.surface(file)) }");
s1("/// The text of the piece `p` of the file written `text`.","/// The names the surface `s` declares and keeps private.
fn private_names(s: AvraSurface) -> List<string> { [f.declared.name! for f in s.faces if !f.exported && f.declared.name != null && f.declared.kind.homed()] }

/// The text of the piece `p` of the file written `text`.");
w("std-avra/src/package.av",$_);

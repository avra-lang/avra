undef $/; sub r { my($f)=@_; open F,$f or die $f; my $x=<F>; close F; $x } sub w { my($f,$x)=@_; open F,">$f.new"; print F $x; close F; rename "$f.new",$f }
sub s1 { my($a,$b)=@_; my $c=()=/\Q$a\E/g; die "$c: $a" unless $c==1; s/\Q$a\E/$b/ }
$_=r("std-avra/src/package.av");
s1("            surfaces
                .map(
                    (s, i) -> s with { apart: private_names(s)
                        .filter((n) -> (keepers.get(\"\${module_of(files[i].path(), root)} \${n}\") ?? []).length > 1) },
                ),","            [s with { apart: private_names(s).filter((n) -> (keepers.get(\"\${module} \${n}\") ?? []).length > 1) } for i, s in surfaces for module in [module_of(files[i].path(), root)]],");
s1("    /// Where each type the files of the parts `parts` of this package declare stands, by its name — a companion's among
    /// them, each file read as its marks leave it.","    /// Where each type the files of the parts `parts` of this package declare stands, by its name — a companion's among
    /// them, each file read as its marks leave it: a private name two files of one module each keep is each file's own,
    /// a companion one file with the file it is made of.");
s1("    /// The run-time bindings of the file `file`'s top level that a fn body of it reads: what no body sees.","    /// The run-time bindings of the file `file`'s top level that a fn body of it reads, and the instances there that
    /// declare nothing: what no body sees.");
s1("        let bound = parts.flat_map(it.bound)\n","        let bound = parts.flat_map(it.bound).concat(self.standing(file).keys())\n");
s1("    /// What the item text `text` hides behind its floors once read","    /// Each instance at the file `file`'s top that is no declaration, by the name it binds: the component it is of.
    \@question
    fn standing(file: AvraSourceFile) -> Map<string, string> {
        let words = self.words(file)
        mut out: Map<string, string> = {}
        for t in self.item_texts(file, words).values() {
            for s in statements(self.item_tree(t, words)) {
                let i? = s.plain()?.instance() else { continue }
                let name? = i.bound()?.written() else { continue }
                out.set(name, i.name() ?? \"\")
            }
        }
        out
    }

    /// What the item text `text` hides behind its floors once read");
s1("            self.aloft(file),\n            self.contexts_seen","            self.aloft(file),\n            self.standing(file),\n            self.contexts_seen");
s/(    AvraFace,\n)/$1    AvraFileWords,\n/; s/(    parsed_file,\n)/$1    parsed_words,\n/;
w("std-avra/src/package.av",$_);
$_=r("std-avra/src/items.av");
s1("    /// What it wraps, each by its moved key:","    /// Whether it is a component whose instances make declarations: it has a `declares`.
    fn makes_declarations() -> bool { self.declared.kind == AvraItemKind.Component && self.members.any(!it.property && it.name == DECLARES) }

    /// What it wraps, each by its moved key:");
s1("/// What a file's context says of","/// The method of a component that makes what an instance of it declares.
export const DECLARES: string = \"declares\"

/// What a file's context says of");
w("std-avra/src/items.av",$_);
$_=r("std-avra/src/generated.av");
s1("        c.members.any(!it.property && it.name == DECLARES)\n","        c.makes_declarations()\n");
s1("const DECLARES: string = \"declares\"\n","");
s1("self.words(file)) }","self.words(file).blocks) }");
s1("    /// What the generators taken from the modules `sources` make of the items of the file `file`, as one text: each
    /// declaration made, in the order its item stands.","    /// What the generators taken from the modules `sources` make of the items of the file `file`, as one text: each
    /// declaration made, in the order its item stands — what a private instance makes private, as the instance is.");
s1("        [wrapper_placed(t, a.ask.owner) for i, a in self.asks(file) if sources","        let items = self.read(file).items
        [if items[a.at].face.keeps_private() { kept_private(t) } else { wrapper_placed(t, a.ask.owner) } for i, a in self.asks(file) if sources");
s1("/// How what a generator answers reads as source,","/// The text `text` a generator made, each declaration of it private.
fn kept_private(text: string) -> string {
    let t = parsed_with(text, grammars_declared(text))
    let marks = [s!.from for d in statements(t) for e in [d.decl()] if e?.exported() != null for s in [t.span_of(e!.at)] if s != null]
    mut out = \"\"
    mut at = 0
    for m in marks {
        out = out + text.substring(at, m)
        at = m + EXPORTED.length
    }
    out + text.substring(at, text.length)
}

/// The word a declaration other files read begins with.
const EXPORTED: string = \"export\"

/// How what a generator answers reads as source,");
w("std-avra/src/generated.av",$_);
$_=r("std-avra/src/items.av");
s1("    /// Whether it is a component whose instances make","    /// Whether it is an instance its file keeps private, and so what it makes.
    fn keeps_private() -> bool { self.instance != null && !self.exported }

    /// Whether it is a component whose instances make");
w("std-avra/src/items.av",$_);
$_=r("std-avra/src/declarations.av");
s1("            !(self.face(e).exported && self.face(s).exported) &&
            !self.wraps_private(e)
    }

    /// Whether the made declaration at `e` wraps a private fn of the file it is made for, whose body stands moved aside.
    fn wraps_private(e: AvraSite) -> bool {
        let origin = self.files[e.file].origin()
        !self.face(e).exported &&
            [s for f, s in self.surfaces if self.files[f] == origin].any((s) -> s.faces.any(it.declared.name == moved_aside(e.name)))
    }
","            self.face(e).exported != self.face(s).exported
    }
");
s1(", moved_aside, read_file",", read_file");
s1("    /// than the one it is written in and not both exported, which is a law of its own: a file's readers cannot tell which
    /// it means, since what a generator makes is kept apart from nothing — but a private fn's wrapper, kept apart as that fn is.","    /// than the one it is written in, one exported and the other not: a file's readers cannot tell which it means. Both
    /// exported is a law of its own, and both private are kept apart.");
w("std-avra/src/declarations.av",$_);

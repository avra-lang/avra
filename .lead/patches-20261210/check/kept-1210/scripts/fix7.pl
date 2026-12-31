sub ed { my($f,@p)=@_; local $/; open F,"<",$f or die $f; my $t=<F>; close F; while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; die "$n in $f: $a" unless $n==1; $t=~s/\Q$a\E/$b/; } open F,">",$f; print F $t; close F }
ed("std-avra/src/declarations.av",
"    /// The laws the sites of `name` break, within one namespace: each later declaration in a file that declared it already;
    /// and each exporting file of a module another file of it already exports the name from.",
"    /// The laws the sites of `name` break, within one namespace: each later declaration in a file that declared it already;
    /// each exporting file of a module another file of it already exports the name from; and each written declaration of a
    /// name a generator makes for another file of its module.",
"        twice.concat(shared)
    }
",
"        let made = [AvraRefusal { file: s.file, item: s.item, voice: made_too(name, self.files[g!.file].origin().shown()) } for s in sites if !self.made(s) for g in [sites.find((e) -> self.made(e) && self.meets(e, s))] if g != null]
        twice.concat(shared).concat(made)
    }

    /// Whether the item at `s` is one a generator made.
    fn made(s: AvraSite) -> bool { self.files[s.file].made_by() != null }

    /// Whether the made declaration at `e` and the written one at `s` are one name of one module, made for another file
    /// than the one it is written in and not both exported, which is a law of its own: a file's readers cannot tell which
    /// it means, since what a generator makes is kept apart from nothing.
    fn meets(e: AvraSite, s: AvraSite) -> bool {
        self.files[e.file].origin() != self.files[s.file] &&
            self.module(e) == self.module(s) &&
            self.space(e) == self.space(s) &&
            !(self.face(e).exported && self.face(s).exported)
    }
",
"fn imported_twice(name: string) -> AvraVoice {",
"fn made_too(name: string, origin: string) -> AvraVoice {
    AvraVoice {
        said: \"`\${name}` is declared here, and a generator makes `\${name}` for `\${origin}` in this module — a name a generator makes is the module's one declaration\",
        help: \"give this one another name\",
    }
}

fn imported_twice(name: string) -> AvraVoice {");
ed("std-avra/src/tests/generated_spec.av",
"/// What a generator makes of an item where it makes nothing.",
"/// What `app` is refused once its other file declares `other`, its generator making `text` for `src/t.av`.
fn met(text: string, other: string) -> string {
    ctx engine = Engine.opened(memory_store(), definitions())
    ctx generating = per_ask((_a) -> AvraGenerated.Made([text]))
    listed(\"let v = 1\\n\")
    ctx.engine.buffered(EnginePlace.Package(\"app\").at(\"src/other.av\"), other)
    APP.checked().map((s) -> \"\${s.file.shown()}: \${s.voice.said}\").join(\" / \")
}

spec \"generated — a name a generator makes is its module's one declaration\" {
    then \"another file of the module keeping that name private is refused at its own declaration\" {
        all_of(
            [
                same(
                    met(\"export type Held = { n: int }\\n\", \"type Held = { s: string }\\n\"),
                    \"app/src/other.av: `Held` is declared here, and a generator makes `Held` for `src/t.av` in this module — a name a generator makes is the module's one declaration\",
                ),
                same(
                    met(\"type Held = { n: int }\\n\", \"export type Held = { s: string }\\n\"),
                    \"app/src/other.av: `Held` is declared here, and a generator makes `Held` for `src/t.av` in this module — a name a generator makes is the module's one declaration\",
                ),
            ],
        )
    }
    then \"a name of another file stands beside what is made\" {
        same(met(\"export type Held = { n: int }\\n\", \"type Kept = { s: string }\\n\"), \"\")
    }
}

/// What a generator makes of an item where it makes nothing.");

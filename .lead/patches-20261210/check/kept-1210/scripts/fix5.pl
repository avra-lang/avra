sub ed { my($f,@p)=@_; local $/; open F,"<",$f or die $f; my $t=<F>; close F; while(@p){ my($a,$b)=splice(@p,0,2); my $n=()=$t=~/\Q$a\E/g; die "$n in $f: $a" unless $n==1; $t=~s/\Q$a\E/$b/; } open F,">",$f; print F $t; close F }
ed("std-avra/src/tests/generated_spec.av",
"/// What a generator makes of an item where it makes nothing.",
"/// What `app` asks its generators again once `\@q.gen` holds one fn more, its tool saying its call reaches the code
/// `before` before the edit and `after` after it.
fn asked_again(before: string?, after: string?) -> string {
    ctx engine = Engine.opened(memory_store(), definitions())
    let said: Cell<string?> = Cell.new(before)
    ctx generating = AvraRunner { run: (asks, _known) -> asks.map(made), codes: (calls) -> calls.map((_c) -> said.get()) }
    listed(MAIN_TEXT)
    APP.made_ahead([AvraPart.Package])
    said.set(after)
    ctx.engine.buffered(EnginePlace.Package(\"\@q.gen\").at(\"src/gen.av\"), \"\${GEN_TEXT}\\nfn more() -> int { 1 }\\n\")
    generators_asked(() -> APP.made_ahead([AvraPart.Package]))
}

spec \"generated — a generator is known by the code its call reaches\" {
    then \"an edit to its package that moves none of that code asks it nothing\" { same(asked_again(\"a\", \"a\"), \"0 asked\") }
    then \"an edit that moves that code asks it again\" { same(asked_again(\"a\", \"b\"), \"1 asked\") }
    then \"where no tool says that code, any edit to what its tool may read asks it again\" { same(asked_again(null, null), \"1 asked\") }
}

/// What a generator makes of an item where it makes nothing.");
ed("std-avra/src/tests/code_hash_spec.av",
"    then \"an edit to the fn's body moves it\" {",
"    then \"an edit to a fn it never calls moves nothing\" {
        same(
            alike(
                \"fn f(n: int) -> int { n + 1 }\\n\\nfn g() -> int { 1 }\\n\\nlet h = code_hash(f)\\nlet k = g()\\n\",
                \"fn g() -> int { 22 }\\n\\nfn f(n: int) -> int { n + 1 }\\n\\nlet h = code_hash(f)\\nlet k = g()\\n\",
            ),
            \"alike\",
        )
    }
    then \"an edit to the fn's body moves it\" {");

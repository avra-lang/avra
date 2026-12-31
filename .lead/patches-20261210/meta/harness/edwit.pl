use strict;
my $f = "$ENV{HOME}/.avra/meta-lane/wt02/packages/std-engine/src/tests/engine_spec.av";
open my $h, '<', $f or die; local $/; my $t = <$h>; close $h;
my $a = "        EngineDefinition {\n            query: \"unhashed\",\n"; my $i = index($t, $a); $i > 0 or die 1;
substr($t, $i, 0) = <<'X';
        EngineDefinition {
            query: "met",
            code: "1",
            input: false,
            run: (e, args) -> {
                let n = number(e, "length", At.from_saved(args)!.path)
                let other = beside().get().first()
                beside().set([])
                if other != null {
                    world().set({"a": "kiwi"})
                    let _ = other!.asked(question("met", "a"))
                }
                Number { n: n }.saved()
            },
        },
X
$a = "    then \"a revert finds the trace it left\" {\n"; $i = index($t, $a); $i > 0 or die 2;
substr($t, $i, 0) = <<'X';
    then "two processes that work one question out at once each find their own trace again" {
        let dir = EnginePath("${env("TMPDIR") ?? "/tmp"}/avra-engine-met-${this_process()}-${now_ms()}")
        let one = Engine.opened(disk_store(dir), definitions())
        beside().set([Engine.opened(disk_store(dir), definitions())])
        world().set({"a": "fig"})
        let _ = one.asked(question("met", "a"))
        let again = [met_again_at(dir, word) for word in ["fig", "kiwi"]]
        let _ = removed_tree(dir.of)
        same(again.join("; "), "3: word; 4: word")
    }
X
$t .= <<'X';

/// What a process opened after answers `met` with where the word is `word`, and what it worked out to.
fn met_again_at(dir: EnginePath, word: string) -> string {
    world().set({"a": word})
    let e = Engine.opened(disk_store(dir), definitions())
    "${number(e, "met", "a")}: ${e.worked().join(" ")}"
}
X
$t =~ s/use \@std\.io\.\{env, remove, /use \@std.io.{env, remove, removed_tree, / or die 3;
open $h, '>', $f or die; print $h $t;

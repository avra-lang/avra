use strict; local $/; my $f='std-avra/src/tests/generated_spec.av'; open my $h,'<',$f; my $t=<$h>; close $h;
$t=~s{/// What `app` asks its generators in a run that edits nothing.*?\n\}\n\n}{/// How many times `app` asks the code of its generator's call over two runs that edit nothing, its tool saying `said` of it.
fn codes_asked(said: fn(AvraToolCall) -> AvraCodeSaid?) -> string {
    let store = memory_store()
    let asks = Cell.new(0)
    for _run in 0..2 {
        ctx engine = Engine.opened(store, definitions())
        ctx generating = AvraRunner {
            run: (asks, _known) -> asks.map(made),
            codes: (calls) -> {
                asks.set(asks.get() + 1)
                calls.map(said)
            },
        }
        listed(MAIN_TEXT)
        APP.made_ahead([AvraPart.Package])
    }
    "\${asks.get()}"
}

}s or die; $t=~s{    let asks = Cell.new\(0\)}{    let heard = Cell.new(0)}; $t=~s{asks\.set\(asks\.get\(\) \+ 1\)}{heard.set(heard.get() + 1)}; $t=~s{"\$\{asks\.get\(\)\}"}{"\${heard.get()}"};
$t=~s{same\("\$\{asked_next\(\(_c\) -> null\)\} / \$\{asked_next\(said_here\)\}", "1 asked / 0 asked"\)}{same("\${codes_asked((_c) -> null)} / \${codes_asked(said_here)}", "2 / 1")} or die;
$t=~s{the next run asks it again, and the one that said its code does not}{each run asks it, and one that was told its code asks it once} or die;
open $h,'>',$f; print $h $t;

use strict; sub ed{my($f,@p)=@_; local $/; open my $h,'<',$f or die $f; my $t=<$h>; close $h; while(@p){my($a,$b)=splice @p,0,2; my $n=()=$t=~/\Q$a\E/g; die "$f: $n of: $a" if $n!=1; $t=~s/\Q$a\E/$b/} open $h,'>',$f; print $h $t}
ed('avra3/src/generators.av',
"    AvraGeneratorAsk,\n    AvraGenerated,\n    AvraRunner,\n    AvraToolAnswer,\n    AvraCodeSaid,\n","    AvraCodeSaid,\n    AvraGeneratorAsk,\n    AvraGenerated,\n    AvraRunner,\n    AvraToolAnswer,\n",
"{TRACE_OFF, TRACE_SWITCH}","{TRACE_OFF, TRACE_SWITCH, in_force}",
"use \@std.engine.hash.{hash}","use \@std.engine.hash.{EngineHash, hash}",
"                .Ready(_command, refusal, named, _dir)","            .Ready(_command, refusal, named, _dir)");
ed('std-avra/src/tests/generated_spec.av',"use \@std.engine.files.{EnginePlace}","use \@std.engine.files.{EngineLocation, EnginePlace, file_text_key}",
"asks it again\" { same(asked_again(null, null), \"1 asked\") }
","asks it again\" { same(asked_again(null, null), \"1 asked\") }
    then \"where its tool's build said nothing, the next run asks it again, and the one that said its code does not\" {
        same(\"\${asked_next((_c) -> null)} / \${asked_next(said_here)}\", \"1 asked / 0 asked\")
    }
    then \"a file its tool's build found absent asks it again once one stands there\" {
        same(\"\${absent_filled(\"src/gone.av\")} / \${absent_filled(\"src/other.av\")}\", \"1 asked / 0 asked\")
    }
",
"spec \"generated — a generator is known by the code its call reaches\"","/// What `app` asks its generators in a run that edits nothing, after one whose tool said `said` of its call.
fn asked_next(said: fn(AvraToolCall) -> AvraCodeSaid?) -> string {
    let store = memory_store()
    let run = () -> {
        ctx engine = Engine.opened(store, definitions())
        ctx generating = AvraRunner { run: (asks, _known) -> asks.map(made), codes: (calls) -> calls.map(said) }
        listed(MAIN_TEXT)
        generators_asked(() -> APP.made_ahead([AvraPart.Package]))
    }
    let _ = run()
    run()
}

/// What `app` asks its generators again once a file stands at `path` of `\@q.gen`, its tool's source refused by a build
/// that found none at `src/gone.av`.
fn absent_filled(path: string) -> string {
    ctx engine = Engine.opened(memory_store(), definitions())
    let gone = EnginePlace.Package(\"\@q.gen\").at(\"src/gone.av\")
    ctx generating = AvraRunner {
        run: (asks, _known) -> asks.map(made),
        codes: (calls) -> {
            let _ = file_text(gone)
            calls.map((_c) -> AvraCodeSaid { code: null, inputs: [file_text_key(gone)] })
        },
    }
    listed(MAIN_TEXT)
    APP.made_ahead([AvraPart.Package])
    ctx.engine.buffered(EnginePlace.Package(\"\@q.gen\").at(path), \"let more = 1\\n\")
    generators_asked(() -> APP.made_ahead([AvraPart.Package]))
}

spec \"generated — a generator is known by the code its call reaches\"");
ed('std-avra/src/tests/generated_spec.av',"file_text_key}","file_text, file_text_key}","AvraRunner, generating","AvraRunner, AvraToolCall, generating");
ed('std-engine/src/files.av',"/// The octets of the file at `at` in the engine in force, text","/// The key the question of the text of the file at `at` is known by.
export fn file_text_key(at: EngineLocation) -> EngineHash { located_question(FILE_TEXT, at).key() }

/// The octets of the file at `at` in the engine in force, text");

std-json, std-action: a control character is written as its escape, and what both generate reads under avra3

`@std/json` had two fns named `quoted`. The one a record's `json_text()` used left a control character under 32 with no letter of
its own as it stood, which no reader of JSON takes, its own included. There is one now, `@std.json.{quoted}`, and a text with
nothing to escape is written without being taken apart. `@std/ui` (the shape of a shipped state) and `@std/validate` (a text shown in an issue) imported it from `@std.json.typed`, where
it no longer stands: one import line moved in each, and nothing else.

avra3 refused every program with an `@json` type: the two `quoted` met in what the generator makes, and the names it made for
itself ended in `$`, where avra3 reads a name past one (`json$key`, as `f$body`). `@std/action` made its names the same way.

`float_text` was two as well, and no program with a float in an `@json` type was built: one now, `@std.json.{float_text}`.

Built and run under avra3, the landed one: std-json's program codec, its three printed lines the same. (A last expression is no longer printed,
so codec's fourth line and the one line of wide_record, which was built too, are not compared.)
Specs: quoted_spec.av is new; codec_test.av and json_adversarial_test.av become specs as they stand. All three pass under avra2.
std-action: its tests form, action, arity and refusal pass under avra2 (54 cases), each run as the only spec of the package, for the run only;
its derive and route tests stop avra2 itself, with this change and without it (`generated_names` asked while it is being answered).
Not proven under avra3: the one line moved in std-ui and in std-validate, and std-action: it cannot yet build one that
reaches @std/http, a component's view, or a @derive(Decode) on a named type.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01QBqJukgeMGYtm6R9BwmUyn

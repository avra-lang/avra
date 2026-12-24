// Self-test for avra-code.ts Phase A (task avra-drer.42): run with `node tools/pi/avra-code.test.ts`.
import assert from "node:assert/strict";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { answerRead, parseRead, prefetchFor, recordStats, statsPath } from "./avra-code.ts";

const dir = mkdtempSync(join(tmpdir(), "avra-code-"));
const statsFile = join(dir, "stats.jsonl");
process.env.AVRA_CODE_STATS = statsFile;
assert.equal(statsPath(), statsFile);
const file = join(dir, "a.av");
const body = Array.from({ length: 30 }, (_, i) => `line ${i + 1}`).join("\n") + "\n";
writeFileSync(file, body);

assert.deepEqual(parseRead(`sed -n '1,10p' ${file}`, dir), { path: file, from: 1, to: 10 });
assert.deepEqual(parseRead(`cd ${dir} && sed -n '5p' a.av`, "/"), { path: file, from: 5, to: 5 });
assert.deepEqual(parseRead(`head -n 7 ${file}`, dir), { path: file, from: 1, to: 7 });
assert.deepEqual(parseRead(`tail -n 4 ${file}`, dir), { path: file, tail: 4 });
assert.equal(parseRead(`sed -n '1,10p' ${file}; echo hi`, dir), null);
assert.equal(parseRead(`grep -n fn ${file}`, dir), null);

const cache = new Map();
const spec = { path: file, from: 1, to: 10 };
assert.equal(answerRead(spec, "c1", cache), null, "first read passes through");
assert.match(answerRead(spec, "c2", cache)!, /unchanged since your read at c1/);
// Overlapping unseen range: only the new lines are shown.
const overlap = answerRead({ path: file, from: 8, to: 15 }, "c3", cache)!;
assert.match(overlap, /only lines not shown before/);
assert.match(overlap, /11: line 11/);
assert.doesNotMatch(overlap, /8: line 8/);
// Edit line 12 only: changed read shows the changed line, not suppressed ones.
writeFileSync(file, body.replace("line 12", "line twelve"));
const changed = answerRead({ path: file, from: 1, to: 30 }, "c4", cache)!;
assert.match(changed, /changed since your read/);
assert.match(changed, /12: line twelve/);
assert.doesNotMatch(changed, /10: line 10/);
assert.match(changed, /29: line 29/, "unseen tail lines shown");

// Prefetch: a grep hitting one definition appends its whole brace-matched body.
const src = join(dir, "b.av");
writeFileSync(
    src,
    [
        "fn alpha(x: int) -> int {",
        "    if x > 0 {",
        "        return 1",
        "    }",
        "    return 0",
        "}",
        "",
        "type Beta = { a: int }",
        "fn gamma() {}",
    ].join("\n") + "\n",
);
const seenSet = new Set<string>();
const out = prefetchFor(`grep -n alpha ${src}`, `${src}:1:fn alpha(x: int) -> int {`, dir, seenSet)!;
assert.ok(out, "a definition hit appends its body");
assert.match(out, /1-6 full body/);
assert.match(out, /return 0/);
assert.match(out, /^}/m);
// Same hit again is not repeated.
assert.equal(prefetchFor(`grep -n alpha ${src}`, `${src}:1:fn alpha(x: int) -> int {`, dir, seenSet), null);
// Four hits: no prefetch.
const four = [1, 2, 3, 4].map((n) => `${src}:${n}:fn f${n}() {}`).join("\n");
assert.equal(prefetchFor(`grep -n fn ${src}`, four, dir, new Set()), null);
// A non-grep command: none.
assert.equal(prefetchFor(`sed -n '1p' ${src}`, `${src}:1:fn alpha`, dir, new Set()), null);
// Brace on the next line.
const multi = join(dir, "c.av");
writeFileSync(multi, "fn delta(a: int)\n{\n    return a\n}\n");
const mout = prefetchFor(`grep -n delta ${multi}`, `${multi}:1:fn delta(a: int)`, dir, new Set())!;
assert.match(mout, /1-4 full body/);

console.log("avra-code tests: all passed");

// Hook wiring: a fake pi captures the tool_result handler; a second read of the same span is answered compactly.
{
    process.env.TMPDIR_TEST = dir;
    const handlers: Record<string, Function> = {};
    const tools: Record<string, any> = {};
    const fakePi = { on: (name: string, fn: Function) => { handlers[name] = fn; }, registerTool: (t: any) => { tools[t.name] = t; } };
    const avraCode = (await import("./avra-code.ts")).default;
    avraCode(fakePi as any);
    assert.deepEqual(Object.keys(tools).sort(), ["def", "outline", "uses"]);
    const run = (command: string, text: string, id: string) =>
        handlers.tool_result({ toolName: "bash", toolCallId: id, input: { command }, content: [{ type: "text", text }] }, { cwd: dir });
    const first = await run(`sed -n '1,10p' a.av`, body, "t1");
    assert.equal(first, undefined, "first read is untouched");
    const second = await run(`sed -n '1,10p' a.av`, body, "t2");
    assert.match(second.content[0].text, /unchanged since your read at t1/);
    const grep = await run(`grep -n gamma ${join(dir, "b.av")}`, `${join(dir, "b.av")}:9:fn gamma() {}`, "t3");
    assert.match(grep.content[0].text, /full body/);
}
console.log("avra-code hook tests: all passed");

// ── Phase B: formatters and tool wiring through a stub warm wisp2 ─────────────────────────────────────────
{
    const { formatDefs, formatOutline, formatUses } = await import("./avra-code.ts");
    const defsText = formatDefs([{ kind: "fn", name: "alpha", file: "a.av", line: 3, end_line: 5, exported: true, head: "export fn alpha()", members: [], body: "export fn alpha() {\n  1\n}" }], false);
    assert.match(defsText, /\[avra-code def\] fn alpha \(export\) a\.av:3-5/);
    assert.match(defsText, /\n  1/);
    assert.equal(formatDefs([]), "[avra-code] no definition found");
    const longBody = Array.from({ length: 200 }, (_, i) => `line ${i}`).join("\n");
    assert.match(formatDefs([{ kind: "fn", name: "big", file: "a.av", line: 1, end_line: 200, exported: false, head: "fn big", members: [], body: longBody }], false), /capped|more lines/);
    assert.match(formatUses("beta", [{ name: "beta", file: "a.av", line: 4, text: "let y = beta(x)" }], false), /a\.av:4: let y = beta\(x\)/);
    assert.equal(formatUses("none", [], false), "[avra-code] no uses of none");
    assert.match(formatOutline("a.av", [{ kind: "type", name: "Pair", file: "a.av", line: 10, end_line: 10, exported: true, head: "export type Pair = {}", members: ["a", "b"] }]), /10-10 type Pair \(export\) \{a, b\}/);

    // A stub binary answering the wisp2 code protocol, so the tools can be exercised end to end.
    const bin = join(dir, "wisp2-stub.mjs");
    writeFileSync(bin, `#!/usr/bin/env node
const [verb, arg] = process.argv.slice(3);
if (verb === "def" && arg === "bad") { console.error("stub refused"); process.exit(2); }
const out = { outline: { file: arg, items: [{ kind: "fn", name: "alpha", file: arg, line: 1, end_line: 1, exported: true, head: "export fn alpha() {}", members: [] }] },
  def: { defs: [{ kind: "fn", name: arg, file: process.argv[5], line: 1, end_line: 1, exported: true, head: "export fn alpha() {}", members: [], body: "export fn alpha() {}" }] },
  uses: { name: arg, uses: [{ name: arg, file: process.argv[5], line: 3, text: "alpha()" }] } };
console.log(JSON.stringify(out[verb]));
`);
    const { chmodSync } = await import("node:fs");
    chmodSync(bin, 0o755);
    process.env.AVRA_WISP2 = bin;
    const handlers: Record<string, Function> = {};
    const tools: Record<string, any> = {};
    const fakePi = { on: (name: string, fn: Function) => { handlers[name] = fn; }, registerTool: (t: any) => { tools[t.name] = t; } };
    const avraCode = (await import("./avra-code.ts")).default;
    avraCode(fakePi as any);
    writeFileSync(join(dir, "target.av"), "export fn alpha() {}\nalpha()\n// bad name mention\n");
    const d = await tools.def.execute("1", { names: ["alpha"] }, null, null, { cwd: dir });
    assert.match(d.content[0].text, /\[avra-code def\] fn alpha/);
    assert.match(d.content[0].text, /export fn alpha\(\) \{\}/);
    const mixed = await tools.def.execute("1b", { names: ["bad", "alpha"] }, null, null, { cwd: dir });
    assert.match(mixed.content[0].text, /wisp2 code def bad failed: stub refused/);
    assert.match(mixed.content[0].text, /\[avra-code def\] fn alpha/);
    assert.match(formatDefs([], "… more than 40 files matched"), /more than 40 files matched/);
    const u = await tools.uses.execute("2", { name: "alpha" }, null, null, { cwd: dir });
    assert.match(u.content[0].text, /uses of alpha \(1\)/);
    assert.match(u.content[0].text, /\.av:3: alpha\(\)/);
    const o = await tools.outline.execute("3", { file: "target.av" }, null, null, { cwd: dir });
    assert.match(o.content[0].text, /outline target\.av/);
    assert.match(o.content[0].text, /1-1 fn alpha \(export\)/);
    delete process.env.AVRA_WISP2;
}
console.log("avra-code phase B tests: all passed");

// Deletion before the requested range shifts lines: the newly shifted lines were never shown and must be shown.
{
    const f = join(dir, "d.av");
    const initial = Array.from({ length: 20 }, (_, i) => `v${i + 1}`).join("\n") + "\n";
    writeFileSync(f, initial);
    const c = new Map();
    assert.equal(answerRead({ path: f, from: 1, to: 10 }, "x1", c), null);
    writeFileSync(f, initial.split("\n").slice(1).join("\n")); // delete line 1
    const out1 = answerRead({ path: f, from: 1, to: 10 }, "x2", c)!;
    assert.match(out1, /changed since your read at x1/);
    assert.match(out1, /10: v11/, "line 10 is old line 11, never shown");
    assert.doesNotMatch(out1, /1: v2/, "old line 2 was shown before and is now line 1");
    // Request again with no further change: now covered.
    assert.match(answerRead({ path: f, from: 1, to: 10 }, "x3", c)!, /unchanged since your read at x2/);
}
// Insertion before the requested range shifts lines: the line now at 10 was old line 9 (never shown).
{
    const f = join(dir, "e.av");
    const initial = Array.from({ length: 20 }, (_, i) => `w${i + 1}`).join("\n") + "\n";
    writeFileSync(f, initial);
    const c = new Map();
    assert.equal(answerRead({ path: f, from: 5, to: 10 }, "y1", c), null);
    const arr = initial.trimEnd().split("\n");
    arr.splice(4, 0, "inserted");
    writeFileSync(f, arr.join("\n") + "\n");
    const out2 = answerRead({ path: f, from: 5, to: 10 }, "y2", c)!;
    assert.doesNotMatch(out2, /6: w5/, "old line 5 was seen and shifted to 6");
    assert.doesNotMatch(out2, /10: w9/, "old line 9 was shown before and shifted to 10");
    assert.match(out2, /5: inserted/, "inserted line at 5 was never shown");
}
console.log("avra-code shift tests: all passed");

// Per-session counters (avra-drer.42.1): each dedupe/prefetch/tool call appends a JSON row, shutdown a summary.
{
    const { readFileSync } = await import("node:fs");
    const rows = () => readFileSync(statsFile, "utf8").trim().split("\n").map((l) => JSON.parse(l));
    const seen = rows();
    assert.ok(seen.some((r) => r.kind === "dedupe" && r.lines > 0), "dedupe rows carry the lines not re-sent");
    assert.ok(seen.some((r) => r.kind === "prefetch" && r.lines > 0), "prefetch row counts the body lines appended");
    let gotPrefetch = 0;
    prefetchFor(`grep -n alpha ${join(dir, "b.av")}`, `${join(dir, "b.av")}:1:fn alpha(x: int) -> int {`, dir, new Set(), (n) => { gotPrefetch = n; });
    assert.equal(gotPrefetch, 6, "prefetch counts each brace-matched body line");
    assert.ok(seen.some((r) => r.kind === "tool" && r.tool === "def"), "def tool call recorded");
    assert.ok(seen.some((r) => r.kind === "tool" && r.tool === "uses"), "uses tool call recorded");
    assert.ok(seen.some((r) => r.kind === "tool" && r.tool === "outline"), "outline tool call recorded");
    assert.ok(seen.every((r) => typeof r.ts === "string" && typeof r.session === "string"));
    // Direct unit check of the writer (no session-log parsing needed).
    const before = rows().length;
    recordStats("unit-session", { kind: "tool", tool: "outline", lines: 2 });
    const last = rows().at(-1)!;
    assert.equal(rows().length, before + 1);
    assert.deepEqual(last.session, "unit-session");
    assert.equal(last.tool, "outline");
    // The hook's shutdown handler writes a summary with the session's totals.
    const handlers: Record<string, Function> = {};
    const fakePi = { on: (name: string, fn: Function) => { handlers[name] = fn; }, registerTool: () => {} };
    (await import("./avra-code.ts")).default(fakePi as any);
    await handlers.session_start({}, { sessionManager: { getSessionId: () => "summary-session" } });
    await handlers.session_shutdown({}, { sessionManager: { getSessionId: () => "summary-session" } });
    const sum = rows().at(-1)!;
    assert.equal(sum.kind, "summary");
    assert.equal(sum.session, "summary-session");
    for (const k of ["dedupe_hits", "lines_not_resent", "prefetch_lines", "def", "uses", "outline"]) assert.equal(typeof sum[k], "number");
}
console.log("avra-code stats tests: all passed");

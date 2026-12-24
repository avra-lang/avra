// avra-code: Pi extension that spends fewer tokens reading Avra code (task avra-drer.42).
// A bash re-read of an unchanged file answers "unchanged since your read at <call>"; a changed one returns only
// changed or unseen lines; a grep hitting at most three definition lines appends each definition's whole
// brace-matched body, capped at 150 lines.
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { createHash } from "node:crypto";
import { execFileSync } from "node:child_process";
import { appendFileSync, existsSync, mkdirSync, readFileSync } from "node:fs";
import { homedir } from "node:os";
import { dirname, isAbsolute, join, resolve } from "node:path";

// Per-session call counters, one JSON row per event plus a summary row on shutdown (task avra-drer.42.1).
export type SessionCounters = {
    session: string; dedupe_hits: number; lines_not_resent: number; prefetch_lines: number;
    def: number; uses: number; outline: number;
};
export const statsPath = (): string => process.env.AVRA_CODE_STATS || join(homedir(), ".avra", "avra-code-stats.jsonl");
export function recordStats(session: string, record: Record<string, unknown>): void {
    try {
        const path = statsPath();
        mkdirSync(dirname(path), { recursive: true });
        appendFileSync(path, JSON.stringify({ ts: new Date().toISOString(), session, ...record }) + "\n");
    } catch {}
}
const sessionOf = (ctx: any, fallback: string): string => ctx?.sessionManager?.getSessionId?.() ?? fallback;

const MAX_DEFS = 3;
const MAX_BODY = 150;
const DEF_LINE = /^\s*(?:export\s+)?(?:static\s+|mut\s+|once\s+)?(?:fn|type|enum|trait|impl|rule|spec)\b/;
const GREP_LINE = /^([^:\n]+):(\d+):(.*)$/;

type LineRange = [number, number];
type FileMemory = { lines: string[]; hash: string; call: string; seen: LineRange[] };
type Cache = Map<string, FileMemory>;
type ReadSpec = { path: string; from: number; to: number } | { path: string; tail: number };

const expandHome = (p: string): string => (p === "~" ? homedir() : p.startsWith("~/") ? homedir() + p.slice(1) : p);
const abs = (base: string, p: string): string => {
    const e = expandHome(p);
    return isAbsolute(e) ? e : resolve(base, e);
};

const splitLines = (text: string): string[] => {
    const lines = text.split("\n");
    if (lines.length && lines[lines.length - 1] === "") lines.pop();
    return lines;
};

// Strip leading `cd <dir> &&` chains so `cd worktree && sed ...` resolves against the right folder.
function stripCd(command: string, cwd: string): { rest: string; cwd: string } {
    let rest = command.trim();
    let base = cwd;
    for (;;) {
        const m = /^cd\s+(?:"([^"]+)"|'([^']+)'|([^\s;&|]+))\s*(?:&&|;)\s*/.exec(rest);
        if (!m) break;
        base = abs(base, m[1] ?? m[2] ?? m[3]);
        rest = rest.slice(m[0].length).trim();
    }
    return { rest, cwd: base };
}

function shellWords(cmd: string): string[] | null {
    const out: string[] = [];
    let cur = "";
    let inWord = false;
    let i = 0;
    while (i < cmd.length) {
        const c = cmd[i];
        if (c === "'" || c === '"') {
            const q = c;
            i++;
            inWord = true;
            while (i < cmd.length && cmd[i] !== q) {
                if (q === '"' && cmd[i] === "\\" && i + 1 < cmd.length) {
                    cur += cmd[i + 1];
                    i += 2;
                    continue;
                }
                cur += cmd[i++];
            }
            if (i >= cmd.length) return null;
            i++;
            continue;
        }
        if (/\s/.test(c)) {
            if (inWord) {
                out.push(cur);
                cur = "";
                inWord = false;
            }
            i++;
            continue;
        }
        if (c === ";" || c === "|" || c === "&" || c === "\n") return null;
        cur += c;
        inWord = true;
        i++;
    }
    if (inWord) out.push(cur);
    return out;
}

function parseRange(expr: string): { from: number; to: number } | null {
    const m = /^(\d+|\$)?(?:,(\d+|\$))?p$/.exec(expr.trim());
    if (!m) return null;
    const num = (s: string | undefined, dflt: number): number | null => {
        if (s === undefined || s === "") return dflt;
        if (s === "$") return Infinity;
        const n = Number(s);
        return Number.isFinite(n) && n > 0 ? n : null;
    };
    if (m[1] === undefined && m[2] === undefined) return null;
    if (m[2] === undefined) {
        const n = num(m[1], 0);
        return n === null ? null : { from: n, to: n };
    }
    const from = num(m[1], 1);
    const to = num(m[2], Infinity);
    return from === null || to === null ? null : { from, to };
}

export function parseRead(command: string, cwd: string): ReadSpec | null {
    const { rest, cwd: base } = stripCd(command, cwd);
    if (!rest || /[\n;]/.test(rest)) return null;
    const piped = /^nl(?:\s+-\w+)*\s+(?:"([^"]+)"|'([^']+)'|([^\s|]+))\s*\|\s*sed\s+-n\s+(?:"([^"]+)"|'([^']+)'|(\S+))\s+(?:"([^"]+)"|'([^']+)'|(\S+))\s*$/.exec(rest);
    if (piped) {
        const range = parseRange(piped[4] ?? piped[5] ?? piped[6]);
        const file = piped[7] ?? piped[8] ?? piped[9];
        return range && file ? { path: abs(base, file), ...range } : null;
    }
    if (rest.includes("|")) return null;
    const words = shellWords(rest);
    if (!words || !words.length) return null;
    const [head, ...args] = words;
    if (head === "cat" && args.length === 1 && !args[0].startsWith("-")) return { path: abs(base, args[0]), from: 1, to: Infinity };
    if (head === "sed" && args[0] === "-n" && args.length === 3) {
        const range = parseRange(args[1]);
        return range ? { path: abs(base, args[2]), ...range } : null;
    }
    if (head === "head" || head === "tail") {
        let n: number | null = null;
        let file: string | null = null;
        for (let i = 0; i < args.length; i++) {
            const a = args[i];
            if (a === "-n") n = Number(args[++i]);
            else if (/^-\d+$/.test(a)) n = Number(a.slice(1));
            else if (/^-\d+$/.test("" + Number(a)) ? false : /^-n\d+$/.test(a)) n = Number(a.slice(2));
            else if (a.startsWith("-")) return null;
            else if (file === null) file = a;
            else return null;
        }
        if (file === null || n === null || !Number.isFinite(n) || n <= 0) return null;
        if (head === "head") return { path: abs(base, file), from: 1, to: n };
        return { path: abs(base, file), tail: n };
    }
    return null;
}

const covers = (seen: LineRange[], from: number, to: number): boolean => seen.some(([a, b]) => a <= from && to <= b);

function mergeSeen(seen: LineRange[], from: number, to: number): LineRange[] {
    const all: LineRange[] = [...seen, [from, to] as LineRange].sort((x, y) => x[0] - y[0]);
    const out: LineRange[] = [];
    for (const r of all) {
        const last = out[out.length - 1];
        if (last && r[0] <= last[1] + 1) last[1] = Math.max(last[1], r[1]);
        else out.push([r[0], r[1]]);
    }
    return out;
}

function uncovered(seen: LineRange[], from: number, to: number): LineRange[] {
    const out: LineRange[] = [];
    let cur = from;
    for (const [a, b] of [...seen].sort((x, y) => x[0] - y[0])) {
        if (b < cur) continue;
        if (a > to) break;
        if (a > cur) out.push([cur, Math.min(to, a - 1)]);
        cur = Math.max(cur, b + 1);
        if (cur > to) break;
    }
    if (cur <= to) out.push([cur, to]);
    return out;
}

// Answer a read from the session's memory of the file: null leaves the tool's output as it was (first read of the
// file, or a range past its end); otherwise the compact answer replaces it.
export function answerRead(spec: ReadSpec, call: string, cache: Cache, onDedupe?: (linesNotResent: number) => void): string | null {
    let text: string;
    try {
        text = readFileSync(spec.path, "utf8");
    } catch {
        return null;
    }
    const lines = splitLines(text);
    const hash = createHash("sha1").update(text).digest("hex");
    const from = "tail" in spec ? Math.max(1, lines.length - spec.tail + 1) : Math.max(1, spec.from);
    const to = "tail" in spec ? lines.length : Math.min(lines.length, spec.to === Infinity ? lines.length : spec.to);
    if (from > to) return null;
    const rangeLabel = from === 1 && to === lines.length ? "whole" : `${from}-${to}`;
    const prev = cache.get(spec.path);
    if (!prev) {
        cache.set(spec.path, { lines, hash, call, seen: [[from, to]] });
        return null;
    }
    if (prev.hash === hash) {
        if (covers(prev.seen, from, to)) {
            prev.seen = mergeSeen(prev.seen, from, to);
            onDedupe?.(to - from + 1);
            return `[avra-code] ${spec.path}:${rangeLabel} unchanged since your read at ${prev.call} (${to - from + 1} lines)`;
        }
        const shown: string[] = [];
        for (const [a, b] of uncovered(prev.seen, from, to))
            for (let n = a; n <= b; n++) shown.push(`${n}: ${lines[n - 1]}`);
        prev.seen = mergeSeen(prev.seen, from, to);
        onDedupe?.(to - from + 1 - shown.length);
        return `[avra-code] ${spec.path}: only lines not shown before (unchanged since your read at ${prev.call}):\n${shown.join("\n")}`;
    }
    const before = prev.call;
    const old = prev.lines;
    let p = 0;
    const minLen = Math.min(old.length, lines.length);
    while (p < minLen && old[p] === lines[p]) p++;
    let s = 0;
    while (s < minLen - p && old[old.length - 1 - s] === lines[lines.length - 1 - s]) s++;
    const suffixStart = old.length - s;
    const delta = lines.length - old.length;
    // Map what was seen in the old file onto the new file: untouched prefix stays, untouched suffix shifts, and
    // anything inside the changed block is dropped so it is shown again if requested.
    const seen: LineRange[] = [];
    for (const [a, b] of prev.seen) {
        const headTo = Math.min(b, p);
        if (a <= headTo) seen.push([a, headTo]);
        const tailFrom = Math.max(a, suffixStart + 1);
        if (tailFrom <= b) seen.push([tailFrom + delta, b + delta]);
    }
    const shown: string[] = [];
    for (let n = from; n <= to; n++) {
        if (!covers(seen, n, n)) shown.push(`${n}: ${lines[n - 1]}`);
    }
    prev.seen = mergeSeen(seen, from, to);
    prev.lines = lines;
    prev.hash = hash;
    prev.call = call;
    const deleted = Math.max(0, suffixStart - p);
    const gone = deleted > 0 ? `; ${deleted} old line(s) gone near ${p + 1}` : "";
    const suppressed = to - from + 1 - shown.length;
    onDedupe?.(suppressed);
    if (!shown.length) {
        return `[avra-code] ${spec.path}:${rangeLabel} unchanged since your read at ${before} (no changed or unseen lines in range)`;
    }
    const kept = suppressed > 0 ? ` (${suppressed} unchanged lines suppressed)` : "";
    const out = `[avra-code] ${spec.path}:${rangeLabel} changed since your read at ${before}${gone}${kept}; changed or unseen lines:\n${shown.join("\n")}`;
    return out;
}

function braceBody(lines: string[], start: number): { body: string[]; end: number; capped: boolean } {
    let depth = 0;
    let opened = false;
    const body: string[] = [];
    for (let i = start; i < lines.length && body.length < MAX_BODY; i++) {
        const line = lines[i];
        body.push(line);
        let inStr: string | null = null;
        for (let j = 0; j < line.length; j++) {
            const c = line[j];
            if (inStr) {
                if (c === "\\" && inStr === '"') j++;
                else if (c === inStr) inStr = null;
                continue;
            }
            if (c === "/" && line[j + 1] === "/") break;
            if (c === '"' || c === "'") {
                inStr = c;
                continue;
            }
            if (c === "{") {
                depth++;
                opened = true;
            } else if (c === "}") {
                depth--;
                if (opened && depth === 0) return { body, end: i, capped: false };
            }
        }
        if (!opened && (line.trim() === "" || i - start >= 8)) return { body, end: i, capped: false };
    }
    return { body, end: start + body.length - 1, capped: body.length >= MAX_BODY || depth > 0 };
}

export function parseGrep(command: string, cwd: string): { cwd: string } | null {
    const { rest, cwd: base } = stripCd(command, cwd);
    if (!rest || /[\n;&]/.test(rest)) return null;
    if (rest.includes("|") && !/\|\s*(head|tail)\b/.test(rest)) return null;
    const words = rest.split(/\s+/);
    return words[0] === "grep" || words[0] === "rg" ? { cwd: base } : null;
}

// Append the full body of each definition a grep hit (at most three); null when there is nothing to append.
export function prefetchFor(command: string, text: string, cwd: string, prefetched: Set<string>, onPrefetch?: (bodyLines: number) => void): string | null {
    const grep = parseGrep(command, cwd);
    if (!grep) return null;
    const hits: Array<{ file: string; line: number }> = [];
    for (const row of text.split("\n")) {
        const m = GREP_LINE.exec(row);
        if (m && DEF_LINE.test(m[3])) hits.push({ file: m[1], line: Number(m[2]) });
    }
    if (!hits.length || hits.length > MAX_DEFS) return null;
    const blocks: string[] = [];
    let bodyLines = 0;
    for (const hit of hits) {
        const path = abs(grep.cwd, hit.file);
        let lines: string[];
        try {
            lines = splitLines(readFileSync(path, "utf8"));
        } catch {
            continue;
        }
        if (hit.line < 1 || hit.line > lines.length) continue;
        const { body, end, capped } = braceBody(lines, hit.line - 1);
        const key = createHash("sha1").update(`${path}:${hit.line}:${body.join("\n")}`).digest("hex");
        if (prefetched.has(key)) continue;
        prefetched.add(key);
        const note = capped ? ` (capped at ${MAX_BODY} lines)` : "";
        blocks.push(`[avra-code] ${hit.file}:${hit.line}-${end + 1} full body${note}:\n${body.join("\n")}`);
        bodyLines += body.length;
    }
    if (!blocks.length) return null;
    onPrefetch?.(bodyLines);
    return "\n\n" + blocks.join("\n\n");
}

// ── Phase B: def / uses / outline over wisp2 code -> avra3 -> std-avra's parser ───────────────────────────

type CodeDef = {
    kind: string; name: string; file: string; line: number; end_line: number;
    exported: boolean; head: string; members: string[]; body: string;
};
type CodeUse = { name: string; file: string; line: number; text: string };
type CodeItem = {
    kind: string; name: string; file: string; line: number; end_line: number;
    exported: boolean; head: string; members: string[];
};

const DEF_CAP = 150;
const USE_CAP = 80;
const FILE_CAP = 40;

// The tree's warm wisp2 binary: env override, this tree's build, or the main checkout's beside git's common dir.
export function wisp2Binary(cwd: string): string | null {
    if (process.env.AVRA_WISP2) return process.env.AVRA_WISP2;
    for (let d = resolve(cwd); ; d = dirname(d)) {
        const p = join(d, "packages", "wisp2", "build", "wisp2");
        if (existsSync(p)) return p;
        if (dirname(d) === d) break;
    }
    try {
        const common = execFileSync("git", ["-C", cwd, "rev-parse", "--path-format=absolute", "--git-common-dir"], {
            encoding: "utf8", stdio: ["ignore", "pipe", "ignore"],
        }).trim();
        const p = join(dirname(common), "packages", "wisp2", "build", "wisp2");
        if (existsSync(p)) return p;
    } catch {}
    return null;
}

function candidates(name: string, cwd: string): { files: string[]; truncated: boolean } {
    const args = ["-l", "-w", "--glob", "*.av", "-g", "!build/**", "-g", "!.avra-cache/**", "--", name, "."];
    try {
        const out = execFileSync("rg", args, { cwd, encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], timeout: 10000 });
        const all = out.split("\n").map((s) => s.trim()).filter(Boolean);
        return { files: all.slice(0, FILE_CAP), truncated: all.length > FILE_CAP };
    } catch (e: any) {
        if (e?.status === 1) return { files: [], truncated: false };
        return { files: [], truncated: false };
    }
}

export function avra3Binary(cwd: string): string | null {
    if (process.env.AVRA3) return process.env.AVRA3;
    for (let d = resolve(cwd); ; d = dirname(d)) {
        const p = join(d, "packages", "avra3", "build", "avra3");
        if (existsSync(p)) return p;
        if (dirname(d) === d) break;
    }
    try {
        const common = execFileSync("git", ["-C", cwd, "rev-parse", "--path-format=absolute", "--git-common-dir"], {
            encoding: "utf8", stdio: ["ignore", "pipe", "ignore"], timeout: 5000,
        }).trim();
        const p = join(dirname(common), "packages", "avra3", "build", "avra3");
        if (existsSync(p)) return p;
    } catch {}
    return null;
}

function runCode(bin: string, args: string[], cwd: string): string {
    const avra3 = avra3Binary(cwd);
    const env = avra3 ? { ...process.env, AVRA3: avra3 } : process.env;
    return execFileSync(bin, ["code", ...args], {
        cwd, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"], maxBuffer: 16 * 1024 * 1024, timeout: 20000, env,
    });
}

export function formatDefs(defs: CodeDef[], note: string = ""): string {
    if (!defs.length) return "[avra-code] no definition found" + (note ? `\n\n${note}` : "");
    const blocks = defs.slice(0, 8).map((d) => {
        const lines = d.body.split("\n");
        const capped = lines.length > DEF_CAP;
        const body = lines.slice(0, DEF_CAP).join("\n") + (capped ? `\n… (${lines.length - DEF_CAP} more lines; wisp2 code def ${d.name})` : "");
        const members = d.members.length ? `\n  members: ${d.members.join(", ")}` : "";
        return `[avra-code def] ${d.kind} ${d.name}${d.exported ? " (export)" : ""} ${d.file}:${d.line}-${d.end_line}${members}\n${body}`;
    });
    const tail = note ? `\n\n${note}` : "";
    return blocks.join("\n\n") + tail;
}

export function formatUses(name: string, uses: CodeUse[], truncated: boolean): string {
    if (!uses.length) return `[avra-code] no uses of ${name}`;
    const shown = uses.slice(0, USE_CAP);
    const lines = shown.map((u) => `${u.file}:${u.line}: ${u.text}`);
    const more = uses.length > shown.length ? `\n… ${uses.length - shown.length} more use(s)` : truncated ? "\n… more files matched than searched" : "";
    return `[avra-code] uses of ${name} (${uses.length}):\n${lines.join("\n")}${more}`;
}

export function formatOutline(file: string, items: CodeItem[]): string {
    if (!items.length) return `[avra-code] ${file}: no top-level items`;
    const lines = items.map((i) => `${i.line}-${i.end_line} ${i.kind}${i.name ? " " + i.name : ""}${i.exported ? " (export)" : ""}${i.members.length ? " {" + i.members.join(", ") + "}" : ""}\n  ${i.head}`);
    return `[avra-code] outline ${file}:\n${lines.join("\n")}`;
}

function registerCodeTools(pi: ExtensionAPI, onTool: (tool: "def" | "uses" | "outline", lines: number) => void) {
    pi.registerTool({
        name: "def",
        label: "Definition",
        description: "Show the whole definition of each Avra name (fn/type/enum/trait/const/state/component) via wisp2 code, which asks avra3/std-avra's parser; replaces grep then sed.",
        parameters: { type: "object", properties: { names: { type: "array", items: { type: "string" }, description: "Avra names to look up" } }, required: ["names"] },
        async execute(_id: string, params: any, _signal: any, _onUpdate: any, ctx: any) {
            const cwd = ctx?.cwd ?? process.cwd();
            const bin = wisp2Binary(cwd);
            if (!bin) {
                onTool("def", 1);
                return { content: [{ type: "text", text: "[avra-code] no wisp2 binary found; set AVRA_WISP2" }], details: {} };
            }
            const parts: string[] = [];
            for (const name of (params.names as string[]).slice(0, 12)) {
                const { files, truncated } = candidates(name, cwd);
                if (!files.length) {
                    parts.push(`[avra-code def] no definition of ${name} found`);
                    continue;
                }
                try {
                    const defs: CodeDef[] = JSON.parse(runCode(bin, ["def", name, ...files], cwd)).defs ?? [];
                    const note = truncated ? `… more than ${FILE_CAP} files matched ${name}; search narrowed to the first ${FILE_CAP}` : "";
                    parts.push(formatDefs(defs, note));
                } catch (e: any) {
                    parts.push(`[avra-code def] wisp2 code def ${name} failed: ${e?.stderr || e?.message || e}`);
                }
            }
            const text = parts.join("\n\n");
            onTool("def", text.split("\n").length);
            return { content: [{ type: "text", text }], details: {} };
        },
    });
    pi.registerTool({
        name: "uses",
        label: "Uses",
        description: "List every reference to an Avra name across the tree, resolved by avra3/std-avra's parser through wisp2 code (declaration excluded).",
        parameters: { type: "object", properties: { name: { type: "string", description: "Avra name to find references to" } }, required: ["name"] },
        async execute(_id: string, params: any, _signal: any, _onUpdate: any, ctx: any) {
            const cwd = ctx?.cwd ?? process.cwd();
            const bin = wisp2Binary(cwd);
            if (!bin) {
                onTool("uses", 1);
                return { content: [{ type: "text", text: "[avra-code] no wisp2 binary found; set AVRA_WISP2" }], details: {} };
            }
            const { files, truncated } = candidates(params.name, cwd);
            if (!files.length) {
                onTool("uses", 1);
                return { content: [{ type: "text", text: `[avra-code] no uses of ${params.name}` }], details: {} };
            }
            try {
                const uses = JSON.parse(runCode(bin, ["uses", params.name, ...files], cwd)).uses ?? [];
                const text = formatUses(params.name, uses, truncated);
                onTool("uses", text.split("\n").length);
                return { content: [{ type: "text", text }], details: {} };
            } catch (e: any) {
                onTool("uses", 1);
                return { content: [{ type: "text", text: `[avra-code] wisp2 code uses failed: ${e?.stderr || e?.message || e}` }], details: {} };
            }
        },
    });
    pi.registerTool({
        name: "outline",
        label: "Outline",
        description: "Show an Avra file's top-level items — kind, name, line span and head — via wisp2 code, which asks avra3/std-avra's parser.",
        parameters: { type: "object", properties: { file: { type: "string", description: "Path to an Avra source file" } }, required: ["file"] },
        async execute(_id: string, params: any, _signal: any, _onUpdate: any, ctx: any) {
            const cwd = ctx?.cwd ?? process.cwd();
            const bin = wisp2Binary(cwd);
            if (!bin) {
                onTool("outline", 1);
                return { content: [{ type: "text", text: "[avra-code] no wisp2 binary found; set AVRA_WISP2" }], details: {} };
            }
            const file = abs(cwd, params.file);
            try {
                const items = JSON.parse(runCode(bin, ["outline", file], cwd)).items ?? [];
                const text = formatOutline(params.file, items);
                onTool("outline", text.split("\n").length);
                return { content: [{ type: "text", text }], details: {} };
            } catch (e: any) {
                onTool("outline", 1);
                return { content: [{ type: "text", text: `[avra-code] wisp2 code outline failed: ${e?.stderr || e?.message || e}` }], details: {} };
            }
        },
    });
}

export default function (pi: ExtensionAPI) {
    const counters: SessionCounters = {
        session: process.env.PI_SESSION_ID ?? "unknown",
        dedupe_hits: 0, lines_not_resent: 0, prefetch_lines: 0, def: 0, uses: 0, outline: 0,
    };
    const begin = (ctx: any): string => {
        counters.session = sessionOf(ctx, counters.session);
        return counters.session;
    };
    registerCodeTools(pi, (tool, lines) => {
        counters[tool]++;
        recordStats(counters.session, { kind: "tool", tool, lines });
    });
    const cache: Cache = new Map();
    const prefetched = new Set<string>();
    pi.on("session_start", async (_event: any, ctx: any) => {
        begin(ctx);
        cache.clear();
        prefetched.clear();
    });
    pi.on("session_shutdown", async (_event: any, ctx: any) => {
        const { session, ...totals } = counters;
        recordStats(begin(ctx), { kind: "summary", ...totals });
    });
    pi.on("tool_result", async (event: any, ctx: any) => {
        if (event.toolName !== "bash" || event.isError || !Array.isArray(event.content)) return;
        const command = event.input?.command;
        if (typeof command !== "string") return;
        const text = event.content.filter((c: any) => c.type === "text").map((c: any) => c.text).join("");
        if (!text) return;
        const session = begin(ctx);
        const cwd = ctx?.cwd ?? process.cwd();
        const call = event.toolCallId ?? "call";
        const extra = prefetchFor(command, text, cwd, prefetched, (lines) => {
            counters.prefetch_lines += lines;
            recordStats(session, { kind: "prefetch", lines });
        });
        if (extra) return { content: [{ type: "text", text: text + extra }] };
        const read = parseRead(command, cwd);
        if (!read) return;
        const answer = answerRead(read, call, cache, (lines) => {
            counters.dedupe_hits++;
            counters.lines_not_resent += lines;
            recordStats(session, { kind: "dedupe", lines });
        });
        if (answer === null) return;
        return { content: [{ type: "text", text: answer }] };
    });
}

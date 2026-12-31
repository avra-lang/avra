// avra-guard: inside the avra tree, Pi holds the same lines Claude's hooks hold (.lead/AGENT_RULES.md §1, §5).
// Refused before it runs: a delete word in a shell command, raw sqlite over the tasks db, Python. The reason says
// what to do instead, so the agent carries on rather than asking the owner.
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { isToolCallEventType } from "@earendil-works/pi-coding-agent";
import { execSync } from "node:child_process";

const TREE = "/Users/tristan/projects/tristanMatthias/avra";

const RULES: Array<[RegExp, string]> = [
    [/(^|[\s;&|(`])(rm|rmdir|unlink|srm)\s/, "a delete word never runs here. Files: `find <path> -delete`; a folder you own: move it to your scratch aside. Never ~/.avra/shared-store, any build/, or a worktree; room is made by `sh tools/free_disk.sh 6000`, silently."],
    [/shared-store|avra-runs\/shared-store/, "the shared warm store is never moved, emptied or rewritten by hand (AGENT_RULES §5)."],
    [/sqlite3[^|;&]*\.tasks\//, "the tasks db is written through the `tasks` CLI only (AGENT_RULES §1)."],
    [/(^|[\s;&|(])python3?(\s|$)/, "no Python in this project: write it in sh, perl or Avra."],
];

// The tree's state at the first run of a session, made by .lead/handoff.sh: the same page Claude's start hook prints.
let told = false;

export default function (pi: ExtensionAPI) {
    pi.on("before_agent_start", async (_event, ctx) => {
        if (told || !(ctx.cwd ?? "").startsWith(TREE)) return;
        told = true;
        let page = "";
        try {
            page = execSync("sh .lead/handoff.sh 2>&1 | head -c 12000", { cwd: TREE, timeout: 60_000, shell: "/bin/sh" }).toString();
        } catch (e: unknown) {
            page = String((e as { stdout?: Buffer }).stdout ?? "handoff.sh did not answer");
        }
        return { message: { customType: "avra-handoff", content: `Where the work stands (from .lead/handoff.sh):\n\n${page}`, display: true } };
    });

    pi.on("tool_call", async (event, ctx) => {
        if (!(ctx.cwd ?? "").startsWith(TREE)) return;
        if (!isToolCallEventType("bash", event)) return;
        const cmd = event.input.command ?? "";
        for (const [re, why] of RULES) {
            if (re.test(cmd) && !(re === RULES[1][0] && !/(\bmv\b|-delete|\btruncate\b|>\s*\S*shared-store)/.test(cmd))) {
                return { block: true, reason: `avra-guard: ${why}` };
            }
        }
    });
}

// The board end to end, headless: the real module + the REAL page glue
// (bootstrap + WASI surface) over a stub document. Each claim below is
// CHECKED — a line says `ok` or `FAILED`, and one failure exits 1 — so
// the wire, the glue, `mount` and the app are proven together before any
// browser is opened. `avra3 test packages/programs page_host` builds the module and runs this.
//
// THE CONTROLS ARE THE LIBRARY'S OWN, so the events are the ones they
// declare: a button's `press`, a checkbox's `change` saying its state, a
// field's `input` saying its text. The demo finds each control as a reader
// of the page would — by its accessible name — and fires the listener the
// page was told to attach, never a synthetic event, so it proves the same
// path the page takes.
import fs from "node:fs";
import { run, parseFrame } from "../../runtime/dom/bootstrap.js";
import { HOST, OP } from "../../runtime/dom/wire.gen.js";
import { wasiPreview1 } from "../../runtime/dom/wasi.js";
import { dispatch, stubDocument, stubElement, textOf } from "../../runtime/dom/stub_dom.js";

const mount = stubElement("root");
// The page's timers, by hand: what was armed, and a way to let it fire.
const armed = new Map();
// The page's fetch, by hand: each call waits for the test to answer it.
const asked = [];
const fetchFn = (url, init) => new Promise((resolve, reject) => asked.push({ url, init, resolve, reject }));
const clock = {
  setTimeout: (fn, ms) => { const h = armed.size + 1; armed.set(h, { fn, ms }); return h; },
  setInterval: (fn, ms) => { const h = armed.size + 1; armed.set(h, { fn, ms }); return h; },
  clearTimeout: (h) => armed.delete(h),
  clearInterval: (h) => armed.delete(h),
};
const style = { textContent: "" };
let frames = 0;
let writes = 0;

// The page's frames, by hand: the program asks for one (requestAnimationFrame)
// and the test lets the display's frame come.
const rafs = [];
const frame = () => { for (const cb of rafs.splice(0)) cb(); };
const { mod, ears } = await run(new Uint8Array(fs.readFileSync(process.argv[2])), {
  document: stubDocument(),
  mount,
  style,
  wasi: (memory) => wasiPreview1(memory, (code) => { throw new Error(`the program exited ${code}`); }),
  sent: (bytes) => { frames++; writes += bytes.length; },
  clock,
  fetch: fetchFn,
  raf: (cb) => rafs.push(cb),
});

// The page as the first paint left it, copied before anything is done to it:
// what a server's HTML stands as before the module runs.
const copied = (n, doc) => {
  const c = n.tagName === "#text" ? doc.createTextNode(n.textContent) : doc.createElement(n.tagName);
  for (const [k, v] of Object.entries(n.attrs)) c.setAttribute(k, v);
  for (const k of n.childNodes) c.insertBefore(copied(k, doc), null);
  return c;
};
const firstPaint = mount.childNodes.map((n) => copied(n, stubDocument()));

const shape = (n) => {
  if (n.tagName === "#text") return `"${n.textContent}"`;
  const cls = n.attrs["class"] ? `.${n.attrs["class"]}` : "";
  const kids = n.childNodes.length ? `{${n.childNodes.map(shape).join(",")}}` : "";
  return `${n.tagName}${cls}${kids}`;
};
const every = (n, hit, out = []) => { if (hit(n)) out.push(n); n.childNodes.forEach((c) => every(c, hit, out)); return out; };
// A control by its accessible name, among those that listen.
const named = (name, under = mount) => every(under, (n) => n.attrs["aria-label"] === name && ears(n.__avra_id).length > 0);
// A keyed row by its key.
const keyed = (key) => every(mount, (n) => n.attrs["data-key"] === key)[0] || null;
const fire = (n) => {
  const [, ear] = ears(n.__avra_id)[0];
  dispatch(mount, n, ear.event, { bubbles: false });
  frame();
  return ear.event;
};
// What one event cost the wire: frames and bytes since the last ask.
const spent = () => { const s = `${frames} frame(s), ${writes} byte(s)`; frames = 0; writes = 0; return s; };

let failed = 0;
// One claim: its words, whether it holds, and what was seen when it does not.
const claim = (words, holds, seen = "") => {
  if (!holds) failed++;
  console.log(`${holds ? "ok    " : "FAILED"} ${words}${holds || seen === "" ? "" : ` — saw ${seen}`}`);
};

claim("the first paint sends the theme's variables and the page's base rule", style.textContent.includes(":root{") && style.textContent.includes("body{"), style.textContent.slice(0, 40));
claim("the first paint is one frame", frames === 1, spent());
spent();
// THE SERVER, BY HAND: the page's fetch is answered from a table of tasks the
// way the board's server answers its doors (GET lists, POST makes, PATCH
// replaces, DELETE removes). The board keeps no copy of its own: every change
// is sent, and the page shows the list the server answers with.
const settle = async () => { for (let k = 0; k < 8; k++) await Promise.resolve(); };
const table = { rows: [], next: 1, refusing: 0, refuseNext: 0, refuseList: 0 };
const seeded = (title, done = false) => table.rows.push({ id: table.next++, title, done });
const wording = (init) => JSON.parse(new TextDecoder().decode(init.body));
const reply = (status, value) => ({ status, arrayBuffer: async () => (value === undefined ? new ArrayBuffer(0) : new TextEncoder().encode(JSON.stringify(value)).buffer) });
const answer = ({ url, init }) => {
  const id = Number(url.split("/")[2]);
  if (init.method === "GET") return table.refuseList ? reply(table.refuseList) : reply(200, table.rows);
  if (table.refusing) return reply(table.refusing);
  if (table.refuseNext > 0 && init.method !== "GET") { table.refuseNext--; return reply(503); }
  if (init.method === "POST") { const row = { ...wording(init), id: table.next++ }; table.rows.push(row); return reply(200, row); }
  const row = table.rows.find((r) => r.id === id);
  if (!row) return reply(404);
  if (init.method === "PATCH") { Object.assign(row, wording(init)); return reply(200, row); }
  table.rows.splice(table.rows.indexOf(row), 1);
  return reply(204);
};
// Every ask the page has made is answered, and each answer is a turn: the change's, then the list the board asks for after it.
const answered = async () => { while (asked.length) { const ask = asked.shift(); ask.resolve(answer(ask)); await settle(); } };
const drain = async () => { await settle(); await answered(); frame(); };
const footerWords = () => every(mount, (n) => n.tagName === "#text" && n.textContent.includes("open ·")).map((n) => n.textContent)[0] || "";

claim("the first paint is the board with no tasks: the server holds them", keyed("1") === null && textOf(mount).includes("Nothing here yet."), shape(mount).slice(0, 80));
claim("the page asks the server for its tasks at start, with a GET for /tasks", asked.length === 1 && asked[0].url === "/tasks" && asked[0].init.method === "GET", `${asked.length}`);
for (const title of ["Draft the spec", "Wire the event channel", "Land the wasm board", "Write the tour"]) seeded(title, title.startsWith("Draft") || title.startsWith("Write"));
await drain();
claim("the server's tasks are the board's: four rows, under the server's keys", ["1", "2", "3", "4"].every((k) => keyed(k) !== null), shape(mount).slice(0, 80));
claim("the footer says nothing of a failed ask", !footerWords().includes("failed"), footerWords());
spent();

// THE PER-ITEM HANDLER: row 3's Remove names row 3's task, and its press is a DELETE.
const row4 = keyed("4");
const remove3 = named("Remove", keyed("3"))[0];
claim("row 3 holds a Remove that listens", Boolean(remove3));
fire(remove3);
await settle();
claim("pressing it sends one DELETE for /tasks/3 and the row is hidden at once", asked.length === 1 && asked[0].url === "/tasks/3" && asked[0].init.method === "DELETE" && keyed("3") === null, `${asked.map((a) => a.init.method + " " + a.url)}`);
await drain();
claim("the server's answer takes the row: 3 is gone and 2 is kept", keyed("3") === null && keyed("2") !== null && table.rows.length === 3);
claim("the row below is the same element: nothing rebuilt it", keyed("4") === row4);
claim("the change costs under 200 bytes of frames: the row goes at once, the list follows", frames <= 2 && writes < 200, spent());
spent();

// The user checks the box; the control says its own state, and the change is a PATCH of the whole task.
const toggle2 = named("Wire the event channel")[0];
claim("row 2's checkbox listens", Boolean(toggle2));
toggle2.checked = true;
fire(toggle2);
await settle();
claim("checking it sends one PATCH for /tasks/2 carrying the task as JSON", asked.length === 1 && asked[0].url === "/tasks/2" && asked[0].init.method === "PATCH" && asked[0].init.headers["content-type"] === "application/json" && new TextDecoder().decode(asked[0].init.body) === '{"done":true,"title":"Wire the event channel"}', `${asked.map((a) => a.init.method + " " + a.url)}`);
await drain();
claim("the server holds it done, and the board shows the server's list in small frames", table.rows.find((r) => r.id === 2).done === true && writes < 400, spent());
spent();

// ADD FROM THE FIELD: the input's own text rides the input event, then the
// Add button sends the task the draft named. THE CARET WITNESS: while the
// user types, the page's own value is never written back to it.
const field = named("New task")[0];
const add = named("Add")[0];
claim("the field and the Add button listen", Boolean(field) && Boolean(add));
let valueWrites = 0;
let typed = "";
Object.defineProperty(field, "value", { get: () => typed, set: (v) => { valueWrites++; typed = v; }, configurable: true });
typed = "Ship the rewrite";
fire(field);
claim("typing writes no value back and sends no frame", valueWrites === 0 && frames === 0, `${valueWrites} write(s), ${spent()}`);
fire(add);
await settle();
claim("Add sends one POST for /tasks carrying the draft, no key", asked.length === 1 && asked[0].url === "/tasks" && asked[0].init.method === "POST" && new TextDecoder().decode(asked[0].init.body) === '{"done":false,"title":"Ship the rewrite"}', `${asked.map((a) => a.init.method + " " + a.url + " " + new TextDecoder().decode(a.init.body ?? new Uint8Array()))}`);
claim("the program clears the field, once", valueWrites === 1 && typed === "", `${valueWrites} write(s), value "${typed}"`);
claim("the row is not the board's until the server answers", keyed("5") === null);
await drain();
claim("the server's task is a row under the server's key", keyed("5") !== null && textOf(keyed("5")).includes("Ship the rewrite"));
spent();

// A PAGE LEFT OPEN: a text the host sent is let go once it is read, so what a day of typing sends is not kept.
const draft = "a letter".repeat(128);
const typing = (times) => { for (let i = 0; i < times; i++) { typed = `${draft} ${i}`; fire(field); } };
typing(100);
const roomBefore = mod.memory.buffer.byteLength;
typing(10000);
const roomGrown = mod.memory.buffer.byteLength - roomBefore;
claim("ten thousand texts typed leave the page no larger", roomGrown === 0, `${roomGrown} octets more`);
typed = "";
fire(field);
spent();

// A TEXT OF ANY LENGTH: the program hands out a seat for the octets the
// field holds, so a value far past any fixed room arrives whole.
const long = "é".repeat(6000);
typed = long;
fire(field);
fire(add);
await drain();
claim("a 12000-octet title is kept whole by the server and shown whole", keyed("6") !== null && textOf(keyed("6")).includes(long) && table.rows.at(-1).title === long);
spent();

// A BURST OF TICKS goes out in click order, one at a time: the task's first change, and only the last
// of the rest, each sent when the one before it has been answered, so the server ends as the last click left it.
// Each answer asks for the list again, and the burst's later layer stands over it until the list catches up.
const burst = named("Wire the event channel")[0];
for (const on of [false, true, false, true]) { burst.checked = on; fire(burst); }
await settle();
claim("four quick ticks send one PATCH and the rest wait", asked.length === 1 && asked[0].init.method === "PATCH" && wording(asked[0].init).done === false, `${asked.map((a) => a.init.method + " " + a.url)}`);
const sentFirst = asked.shift();
sentFirst.resolve(answer(sentFirst));
await settle();
claim("its answer sends the last tick alone, and asks for the list again", asked.length === 2 && asked[0].init.method === "PATCH" && wording(asked[0].init).done === true && asked[1].url === "/tasks" && table.rows.find((r) => r.id === 2).done === false, `${asked.map((a) => a.init.method + " " + a.url)}`);
claim("the box still shows the last click while the list catches up", burst.checked === true);
await drain();
claim("the server holds the last click's state, and nothing is left to ask", table.rows.find((r) => r.id === 2).done === true && asked.length === 0);
spent();

// ── THE WRITES UNDER ATTACK ──
const doneOf = (id) => table.rows.find((r) => r.id === id)?.done;
const sentTo = () => asked.map((a) => `${a.init.method} ${a.url}`);
const cleared = () => every(mount, (n) => n.attrs["aria-label"] === "Clear done")[0];
const offered = () => cleared().attrs["disabled"] === undefined;
// TICKS ON TWO TASKS in one tick are two queues: each goes out at once.
{
  const a = named("Draft the spec")[0];
  const b = named("Wire the event channel")[0];
  a.checked = false;
  fire(a);
  b.checked = false;
  fire(b);
  await settle();
  claim("quick ticks on two tasks send one write each, together", asked.length === 2 && sentTo().sort().join() === "PATCH /tasks/1,PATCH /tasks/2", sentTo());
  await drain();
  claim("and both end as clicked", doneOf(1) === false && doneOf(2) === false);
  a.checked = true;
  fire(a);
  b.checked = true;
  fire(b);
  await drain();
  spent();
}
// A REMOVE WHILE A TICK IS IN FLIGHT waits for it, then goes out alone: the task ends gone and nothing is refused.
{
  const c = named("Write the tour")[0];
  c.checked = false;
  fire(c);
  await settle();
  fire(named("Remove", keyed("4"))[0]);
  await settle();
  claim("a remove while a tick is in flight waits behind it", sentTo().join() === "PATCH /tasks/4", sentTo());
  const first = asked.shift();
  first.resolve(answer(first));
  await settle();
  claim("its answer sends the remove, the one write out", sentTo().filter((s) => !s.startsWith("GET")).join() === "DELETE /tasks/4", sentTo());
  await drain();
  claim("the task is gone from the server and the board, with nothing refused", doneOf(4) === undefined && keyed("4") === null && !footerWords().includes("failed"), footerWords());
  spent();
}
// THE BOARD COUNTS WHAT IT SHOWS, a change on its way included, so Clear done judges a tick pressed just before it.
{
  const c = named("Write the tour")[0] ?? named("Draft the spec")[0];
  const doneShown = () => Number((footerWords().match(/(\d+) done/) || [])[1]);
  const before = doneShown();
  c.checked = !c.checked;
  fire(c);
  await settle();
  claim("a tick on its way is counted at once", doneShown() === before + (c.checked ? 1 : -1) && asked.length === 1, `${before} then ${doneShown()}`);
  await drain();
  claim("and the count stands once the server has answered", doneShown() === before + (c.checked ? 1 : -1) && offered() === (doneShown() > 0), `${doneShown()}`);
  c.checked = !c.checked;
  fire(c);
  await drain();
  spent();
}
// THE LIST'S OWN ASK REFUSED after a change: the footer says so, and the next change's ask restores the board.
{
  table.refuseList = 503;
  const c = named("Draft the spec")[0];
  c.checked = !c.checked;
  fire(c);
  await drain();
  claim("a refused list ask is said in the footer", footerWords().includes("load failed: status 503"), footerWords());
  claim("and the board keeps the rows it had drawn, never an empty list", every(mount, (n) => n.attrs["data-key"] !== undefined).length > 0, `${every(mount, (n) => n.attrs["data-key"] !== undefined).length}`);
  table.refuseList = 0;
  typed = "Restore the board";
  fire(field);
  fire(add);
  await drain();
  claim("the next change's list ask restores the board", keyed("1") !== null && !footerWords().includes("failed"), footerWords());
  spent();
}
// A REFUSED FIRST WRITE does not stop the run: the last click still goes out and the server ends as it left it.
{
  const box = named("Ship the rewrite")[0];
  const was = doneOf(5);
  table.refuseNext = 1;
  for (const on of [!was, was, !was]) { box.checked = on; fire(box); }
  await drain();
  claim("a refused first write of a burst does not stop the last", doneOf(5) === !was, `${doneOf(5)}`);
  // THE LAST WRITE REFUSED: the footer says so and the board shows what the server holds.
  table.refuseNext = 2;
  for (const on of [was, !was]) { box.checked = on; fire(box); }
  await drain();
  claim("a refused last write is said in the footer", footerWords().includes("save failed: status 503"), footerWords());
  claim("and it leaves Clear done offered again, not dark for good", offered(), `${cleared().attrs["disabled"]}`);
  claim("and the server still holds what the last accepted write left", doneOf(5) === !was);
  table.refuseNext = 0;
  spent();
}
// A WRITE THAT NEVER REACHES THE SERVER (the fetch fails) is said in the footer, and the next click on the task is sent, not queued behind it.
{
  const box = named("Ship the rewrite")[0];
  box.checked = !doneOf(5);
  fire(box);
  await settle();
  const lost = asked.shift();
  lost.reject(new Error("offline"));
  await settle();
  frame();
  claim("a write that never reached the server is said in the footer", footerWords().includes("save failed: offline"), footerWords());
  claim("and it leaves Clear done offered again", offered(), `${cleared().attrs["disabled"]}`);
  box.checked = !doneOf(5);
  fire(box);
  await settle();
  claim("the next click on that task is sent, not queued behind the lost write", asked.length === 1 && asked[0].init.method === "PATCH", sentTo());
  await drain();
  claim("and the server ends as that click left it", doneOf(5) === box.checked);
  spent();
}

// A HELD MODE IS ONE WORD: every colour carries its light and its dark value,
// the page follows the reader's settings until a mode is held (Auto), and
// holding one rewrites the scheme and moves no colour and no element.
const sheet = style.textContent;
fire(named("Dark")[0]);
const darkened = style.textContent;
fire(named("Light")[0]);
const lightened = style.textContent;
fire(named("Auto")[0]);
claim("Auto follows the reader's scheme, Dark and Light each hold their own, and Auto goes back", sheet.includes("color-scheme:light dark;") && darkened === sheet.replace("color-scheme:light dark;", "color-scheme:dark;") && lightened === sheet.replace("color-scheme:light dark;", "color-scheme:light;") && style.textContent === sheet, [darkened.match(/color-scheme:[a-z ]+;/)?.[0], lightened.match(/color-scheme:[a-z ]+;/)?.[0], style.textContent.match(/color-scheme:[a-z ]+;/)?.[0]]);
fire(named("Dark")[0]);

// EVERY WORD READS ON EVERY SURFACE, AND EVERY PAIR ON ITSELF: the colours
// the sheet names, in each scheme, as WCAG contrast — the least a reader
// with ordinary sight needs is 4.5 to 1.
const dials = (css) => Object.fromEntries([...css.split("}")[0].matchAll(/--((?:tone|on|ink)-[a-z-]+):light-dark\((#[0-9A-Fa-f]{6}),(#[0-9A-Fa-f]{6})\)/g)].map((m) => [m[1], [m[2], m[3]]]));
const light = (hex) => {
  const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
const ratio = (x, y) => { const [a, b] = [light(x), light(y)].sort((p, q) => q - p); return (a + 0.05) / (b + 0.05); };
const words = ["text", "muted", "danger", "success", "warning", "link"];
const grounds = ["canvas", "surface", "surface-raised", "surface-sunk"];
const faint = (css, scheme) => {
  const named = dials(css);
  const at = (key) => named[key][scheme];
  const over = words.flatMap((ink) => grounds.map((ground) => [`${ink} on ${ground}`, at(`ink-${ink}`), at(`tone-${ground}`)]));
  const pairs = Object.keys(named).filter((key) => key.startsWith("on-")).map((key) => [`${key} on its fill`, at(key), at(`tone-${key.slice(3)}`)]);
  return over.concat(pairs).map(([pair, x, y]) => ({ pair, ratio: ratio(x, y) })).filter((seen) => seen.ratio < 4.5).map((seen) => `${seen.pair} ${seen.ratio.toFixed(2)}`);
};
claim("each colour the sheet names carries its light and its dark value, and the stronger ones wait on the reader's contrast setting", Object.keys(dials(sheet)).length >= 20 && (sheet.split("}")[0].match(/light-dark\(/g) ?? []).length === Object.keys(dials(sheet)).length && sheet.includes("@media (prefers-contrast: more){:root{"));
claim("every word reads on every surface, and every pair on its fill, in the light scheme", faint(sheet, 0).length === 0, faint(sheet, 0).join(", "));
claim("every word reads on every surface, and every pair on its fill, in the dark scheme", faint(sheet, 1).length === 0, faint(sheet, 1).join(", "));

// A SOURCE IS THE HOST'S TIMER: a press asks, the page arms a timer, its
// firing is a turn, and the footer says so.
spent();
const remind = named("Remind me")[0];
claim("the footer holds a Remind me that listens", Boolean(remind));
claim("before the reminder the footer does not say it", !footerWords().includes("reminder"), footerWords());
fire(remind);
claim("pressing it arms one timer of 100 ms on the page's clock", armed.size === 1 && [...armed.values()][0].ms === 100, `${armed.size}`);
claim("asking cost no frame: nothing changed on the page", frames === 0, spent());
[...armed.values()][0].fn();
frame();
claim("the timer firing is a turn: the footer says the reminder", footerWords().includes("reminder"), footerWords());
spent();

// A REFUSAL IS SHOWN IN WORDS, and the board still shows the server's list:
// a change the server refuses is a change the board never made.
table.refusing = 503;
fire(named("Remove", keyed("6"))[0]);
await drain();
claim("a refused change shows as the words the answer gave", footerWords().includes("save failed: status 503"), footerWords());
claim("and the board shows what the server holds: row 6 is still there", keyed("6") !== null && table.rows.length === 5);
table.refusing = 0;
spent();
fire(named("Remove", keyed("6"))[0]);
await drain();
claim("the next change the server takes clears the words, and the row goes", !footerWords().includes("failed") && keyed("6") === null && table.rows.length === 4, footerWords());
spent();

// TURNS THAT LAND TOGETHER ARE ONE PAINT: a timer and the answers to a change
// in one tick wait for the display's frame, which walks the view once and
// sends one frame; a frame nothing asked for walks nothing; and an EVENT shows
// what is pending first, because the user acts on the screen they saw.
typed = "Both sources";
fire(field);
fire(add);
fire(remind);
await settle();
frame();
spent();
const walks = () => Number(mod.avra_ui_walks());
let walked = walks();
const reminderTimer = [...armed.values()].slice(-1)[0];
await settle();
await answered();
reminderTimer.fn();
claim("nothing is painted until the frame comes: no frame sent, no walk", frames === 0 && walks() === walked, `${frames} frame(s), ${walks() - walked} walk(s)`);
frame();
claim("the frame is one frame and one walk for both sources", frames === 1 && walks() - walked === 1, `${spent()}, ${walks() - walked} walk(s)`);
claim("what each source did shows in it", keyed(String(table.rows.at(-1).id)) !== null && footerWords().includes("reminder"), footerWords());
frame();
claim("a frame nothing asked for walks nothing", walks() - walked === 1, `${walks() - walked}`);
spent();

// An answer lands, then the user presses before the frame: the press meets the
// screen the user saw, so the pending paint is shown first.
walked = walks();
const mode = named("Light")[0];
const [, mode_ear] = ears(mode.__avra_id)[0];
const dark = () => dispatch(mount, mode, mode_ear.event, { bubbles: false });
typed = "Press after";
fire(field);
fire(add);
await settle();
await answered();
spent();
walked = walks();
dark();
claim("a press after a pending answer shows the answer first, then its own change", frames === 1 && walks() - walked === 1 && keyed(String(table.rows.at(-1).id)) !== null, `${frames} frame(s), ${walks() - walked} walk(s)`);
frame();
claim("and the press's own frame follows at the display's frame", walks() - walked === 2 && style.textContent.includes("color-scheme:light;"), `${walks() - walked}`);
spent();

// ── a server's page, adopted ──
const serverPrint = process.argv[3];
// What a request decided, shipped beside the server's page: the module starts
// from it, so the page it draws is the one the server drew.
const shipped = new TextEncoder().encode(process.argv[6] ?? "");
const withState = async () => {
  const doc = stubDocument();
  const at = stubElement("root");
  await run(new Uint8Array(fs.readFileSync(process.argv[2])), {
    document: doc,
    mount: at,
    style: { textContent: "" },
    wasi: (memory) => wasiPreview1(memory, (code) => { throw new Error(`the program exited ${code}`); }),
    clock,
    fetch: fetchFn,
    raf: (cb) => rafs.push(cb),
    state: shipped,
  });
  await settle();
  return at.childNodes.map((n) => copied(n, stubDocument()));
};
const servedPaint = await withState();
claim("a module started from the shipped state draws another page than its own default", servedPaint.map(shape).join() !== firstPaint.map(shape).join());
const serverBytes = Number(process.argv[4]);
const adopting = async (print, early = null) => {
  const doc = stubDocument();
  const at = stubElement("root");
  at.setAttribute("data-avra-print", print);
  const placed = servedPaint.map((n) => copied(n, doc));
  for (const n of placed) at.insertBefore(n, null);
  if (early !== null) every(at, (n) => n.attrs["aria-label"] === "New task")[0].value = early;
  const sentFrames = [];
  const sizes = [];
  const quiet = console.warn;
  console.warn = () => {};
  const { ears: heard } = await run(new Uint8Array(fs.readFileSync(process.argv[2])), {
    document: doc,
    mount: at,
    style: { textContent: "" },
    wasi: (memory) => wasiPreview1(memory, (code) => { throw new Error(`the program exited ${code}`); }),
    sent: (bytes) => { sizes.push(bytes.length); sentFrames.push(parseFrame(bytes)); },
    clock,
    fetch: fetchFn,
    raf: (cb) => rafs.push(cb),
    state: shipped,
  });
  await settle();
  console.warn = quiet;
  return { at, placed, sentFrames, sizes, heard };
};
const kept = await adopting(serverPrint);
const all = kept.sentFrames.flat();
const first = kept.sentFrames[0] ?? [];
claim("the server's print is the number the module folds from the same view", first[0]?.op === OP.adopt && first[0].kinds.length > 0, serverPrint);
claim("an adopted page builds nothing", all.filter((p) => p.op === OP.create || p.op === OP.create_text).length === 0, `${all.length} patch(es)`);
claim("the first paint over an adopted page is the adoption, then define and listen only", first.length > 1 && first.slice(1).every((p) => p.op === OP.listen || p.op === OP.define), first.map((p) => p.op).join(","));
claim("the server's nodes are the page the module stands on", kept.at.childNodes.length === kept.placed.length && kept.placed.every((n, j) => kept.at.childNodes[j] === n));
claim("the adopted page is the page the module drew itself", kept.at.childNodes.map(shape).join() === servedPaint.map(shape).join());
claim("the first frame over an adopted page is under 1500 bytes (9326 without a server page)", kept.sizes[0] < 1500, `${kept.sizes[0]}`);
claim(`the server's page is ${serverBytes} bytes of HTML`, serverBytes > 0);
const early = await adopting(serverPrint, "typed early");
{
  const add = every(early.at, (n) => n.attrs["aria-label"] === "Add" && early.heard(n.__avra_id).length > 0)[0];
  const [, ear] = early.heard(add.__avra_id)[0];
  dispatch(early.at, add, ear.event, { bubbles: false });
  frame();
  await settle();
  await drain();
  const all = every(early.at, (n) => n.attrs["aria-label"] === "All" && early.heard(n.__avra_id).length > 0)[0];
  const [, all_ear] = early.heard(all.__avra_id)[0];
  dispatch(early.at, all, all_ear.event, { bubbles: false });
  frame();
  await settle();
  claim("text typed before the program stood is the program's when it adds the task", textOf(early.at).includes("typed early"), textOf(early.at).slice(0, 60));
}
const torn = await adopting(String(Number(serverPrint) + 1));
const tornCreates = torn.sentFrames.flat().filter((p) => p.op === OP.create).length;
claim("a print that is not the module's empties the page and draws it again", torn.sentFrames[0][0].kinds.length === 0 && tornCreates > 0 && torn.at.childNodes.map(shape).join() === servedPaint.map(shape).join());

// ── a module swapped under the page ──
const editedWasm = process.argv[5];
const swapping = async () => {
  const doc = stubDocument();
  const at = stubElement("root");
  const sentFrames = [];
  const timers = new Map();
  const own = {
    setTimeout: (fn, ms) => { const h = timers.size + 1; timers.set(h, fn); return h; },
    setInterval: (fn, ms) => { const h = timers.size + 1; timers.set(h, fn); return h; },
    clearTimeout: (h) => timers.delete(h),
    clearInterval: (h) => timers.delete(h),
  };
  const frames2 = [];
  let swap = null;
  const { ears: heard } = await run(new Uint8Array(fs.readFileSync(process.argv[2])), {
    document: doc,
    mount: at,
    style: { textContent: "" },
    wasi: (memory) => wasiPreview1(memory, (code) => { throw new Error(`the program exited ${code}`); }),
    sent: (bytes) => sentFrames.push(parseFrame(bytes)),
    clock: own,
    fetch: fetchFn,
    raf: (cb) => frames2.push(cb),
    hot: (s) => { swap = s; },
  });
  await settle();
  return { at, heard, sentFrames, swap: (path) => swap(new Uint8Array(fs.readFileSync(path))), timers, frames2 };
};
const nodesOf = (n) => [n, ...n.childNodes.flatMap(nodesOf)];
// A module whose fns `cut` answer none, as one does that a cancel cut, and what the console hears of its swap for itself.
const swappedCut = async (cut) => {
  const { instantiate } = WebAssembly;
  const { warn } = console;
  const told = [];
  WebAssembly.instantiate = async (...given) => {
    const { exports } = await instantiate(...given);
    return { exports: { ...exports, ...Object.fromEntries(cut.map((name) => [name, () => 0])) } };
  };
  const s = await swapping().finally(() => { WebAssembly.instantiate = instantiate; });
  const before = s.at.childNodes.map(shape).join();
  console.warn = (...words) => told.push(words.join(" "));
  try { await s.swap(process.argv[2]); await settle(); } finally { console.warn = warn; }
  return { told, kept: s.at.childNodes.map(shape).join() === before };
};
{
  const whole = await swappedCut([]);
  claim("a swap whose module says its page and its state tells the console nothing", whole.kept && whole.told.length === 0, whole.told.join(" / "));
  const page = await swappedCut([HOST.said]);
  claim("after a module cut before it said its page the next draws the same page from nothing, and the console is told", page.kept && page.told.length === 1 && page.told[0].includes("said no page"), page.told.join(" / "));
  const state = await swappedCut([HOST.state_said]);
  claim("one cut before it said its state leaves the page as it is, and the console is told", state.kept && state.told.length === 1 && state.told[0].includes("said no state"), state.told.join(" / "));
}
{
  const s = await swapping();
  const before = s.at.childNodes.flatMap(nodesOf);
  const shapeBefore = s.at.childNodes.map(shape).join();
  s.sentFrames.length = 0;
  await s.swap(process.argv[2]);
  await settle();
  const ops = s.sentFrames.flat();
  const after = s.at.childNodes.flatMap(nodesOf);
  claim("a swap to the same module keeps every element the page holds", before.length === after.length && before.every((n, j) => after[j] === n), `${before.length} vs ${after.length}`);
  claim("a swap to the same module says define and listen and nothing built", ops.length > 0 && ops.every((p) => p.op === OP.listen || p.op === OP.define), ops.map((p) => p.op).join(","));
  claim("and the page it leaves is the page it had", s.at.childNodes.map(shape).join() === shapeBefore);
}
{
  const s = await swapping();
  const remind = every(s.at, (n) => n.attrs["aria-label"] === "Remind me" && s.heard(n.__avra_id).length > 0)[0];
  const [, ear] = s.heard(remind.__avra_id)[0];
  dispatch(s.at, remind, ear.event, { bubbles: false });
  for (const cb of s.frames2.splice(0)) cb();
  await settle();
  const armedBefore = s.timers.size;
  await s.swap(process.argv[2]);
  await settle();
  claim("a swap lets go of the timers the module that stood down armed", armedBefore > 0 && s.timers.size === 0, `${armedBefore} then ${s.timers.size}`);
  claim("a swap starts the module from its own state over the page the host holds", s.at.childNodes.map(shape).join() === firstPaint.map(shape).join());
}
{
  const s = await swapping();
  const before = s.at.childNodes.flatMap(nodesOf);
  s.sentFrames.length = 0;
  await s.swap(editedWasm);
  await settle();
  const ops = s.sentFrames.flat();
  const texts = ops.filter((p) => p.op === OP.set_text);
  const built = ops.filter((p) => [OP.create, OP.create_text, OP.remove, OP.place].includes(p.op));
  const after = s.at.childNodes.flatMap(nodesOf);
  claim("an edited view is applied as one set_text and nothing built", texts.length === 1 && texts[0].content === "Tasks today" && built.length === 0, ops.map((p) => p.op).join(","));
  claim("and every element the page held stands", before.length === after.length && before.every((n, j) => after[j] === n));
}

console.log(failed === 0 ? "ui-board: every claim holds" : `ui-board: ${failed} claim(s) FAILED`);
process.exit(failed === 0 ? 0 : 1);

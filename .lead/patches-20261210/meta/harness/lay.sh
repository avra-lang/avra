# lay.sh <from packages> <tree>: the compaction alone, laid in <tree> over 08's engine
P=${2:?}/packages/std-engine/src; perl -0pi -e 's/\ntype EngineCompacted =/\nexport type EngineCompacted =/; s/\nfn compacted_key\(/\nexport fn compacted_key(/' $P/frontier.av
grep -q meta_alone $P/c/std_engine_store.c || cat >> $P/c/std_engine_store.c <<'C'

/* Every store opened from here waits for this one to close: 0, or -1 where one stands open. */
int64_t meta_alone(void* p) { return stood(p, LOCK_EX | LOCK_NB); }
C
cp ${1:?}/alone_spec.av $P/tests/
grep -c 'export fn compacted_key\|export type EngineCompacted ' $P/frontier.av
grep -q 'fn kept_at' $P/frontier.av || cat >> $P/frontier.av <<'A'

impl Engine {
    /// When the frontier `name` was last told kept, as its keeper says it: 0 where none does.
    fn kept_at(name: string) -> int {
        let saved? = self.named_blob(keeper_key(name)) else { return 0 }
        EngineKeeper.from_saved(saved)?.kept_ms ?? 0
    }

    /// What the frontier `name`, laid as `layout`, names and the store no longer holds, counted by kind.
    fn missing_of(name: string, layout: string) -> string {
        let h? = self.store.named(frontier_key(name, layout)) else { return "none stands" }
        let f? = self.frontier_saved(h) else { return "not to be read" }
        mut answers = 0
        mut questions = 0
        mut traces = 0
        mut kept = 0
        for p in f.held {
            if !self.store.contains(p.answer) { answers = answers + 1 }
            if !self.store.contains(p.key) { questions = questions + 1 }
            let b = self.store.named(traces_key(p.key))
            if b != null && !self.store.contains(b!) { traces = traces + 1 }
            for t in self.kept_traces(p.key)?.newest ?? [] { for k in t.kept { if t.answer == p.answer && !self.store.contains(k) { kept = kept + 1 } } }
        }
        "${answers} answers, ${questions} questions, ${traces} trace lists, ${kept} files a trace kept"
    }

    /// The frontier `name`, however it is laid, told kept by a program that is nowhere.
    fn let_go_of(name: string) {
        for k in [keeper_key(name), keeper_key("${LAYOUT}${name}")] { self.store.name(k, self.store.kept(EngineKeeper { root: "/nowhere/let-go-of", kept_ms: 0 }.saved())) }
    }
}
A
perl -pi -e "s/^const LIMIT: int = 30000000\$/const LIMIT: int = 900000000/" $2/packages/std-test/src/run.av; grep -c "LIMIT: int = 900000000" $2/packages/std-test/src/run.av

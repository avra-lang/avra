// The compiler's LLVM binding — pure C over LLVM's C API, OURS:
// llvm_api.av declares against exactly these symbols, and a builder
// is added HERE when the backend declares it, never hunted for
// elsewhere. Every fn below is named by the tree; one that is not
// is debris. Targets the LLVM 21 C API.

#include <math.h>
#include <string.h>
#include <llvm-c/Core.h>
#include <llvm-c/Analysis.h>
#include <llvm-c/Target.h>
#include <llvm-c/TargetMachine.h>
#include <llvm-c/Transforms/PassBuilder.h>
#include <llvm-c/Error.h>
#include <llvm-c/Linker.h>
#include <llvm-c/Comdat.h>
#include "llvm_wrapper.h"
#include <stdlib.h>
#include <string.h>
void avra_trap(const char* msg);
#include <stdio.h>
#include <stdarg.h>
#include <unistd.h>
#include <fcntl.h>
#include <pthread.h>
#include <stddef.h>
#include <time.h>
#include <errno.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include "avra_box.h"

// The runtime's hot leaves as bitcode (`hot_linked`), made by the LLVM this links; none where none stands.
#if defined(AVRA_HOT_LEAVES) && __has_embed(AVRA_HOT_LEAVES) == __STDC_EMBED_FOUND__
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wc23-extensions"
static const unsigned char avra_hot_bc[] = {
#embed AVRA_HOT_LEAVES
};
#pragma clang diagnostic pop
static const unsigned long avra_hot_bc_len = sizeof avra_hot_bc;
#else
static const unsigned char avra_hot_bc[1] = {0};
static const unsigned long avra_hot_bc_len = 0;
#endif

// ── Context / Module / Builder ──

// ── The emit's own clock (`AVRA_EMIT_TIMES=1`) ──
// Per build: the CPU the program's thread spends building modules, the wall it
// waits for a worker's room, and each worker's CPU in the optimizer and the code
// generator; said when `avra_llvm_objects_unwritten` has waited for them all.
typedef struct EmitClock {
    int on, modules;
    long fns, instrs;
    double built, waited, passes, codegen, first, last;
} EmitClock;
static EmitClock emit_clock = { -1, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
static _Thread_local double module_opened = -1;
static pthread_mutex_t emit_mu;

static double clock_seconds(clockid_t id) {
    struct timespec t;
    clock_gettime(id, &t);
    return (double)t.tv_sec + (double)t.tv_nsec / 1e9;
}

static int emit_timed(void) {
    if (emit_clock.on < 0) { const char* v = getenv("AVRA_EMIT_TIMES"); emit_clock.on = v != NULL && strcmp(v, "1") == 0; }
    return emit_clock.on;
}

LLVMContextRef avra_llvm_context_create(void) {
    if (emit_timed()) module_opened = clock_seconds(CLOCK_THREAD_CPUTIME_ID);
    return LLVMContextCreate();
}

// The values of a module no one reads as text keep no names: an object never
// carries them, and naming every value costs the building and the code
// generator alike.
void avra_llvm_context_unnamed(LLVMContextRef ctx) {
    LLVMContextSetDiscardValueNames(ctx, 1);
}

void avra_llvm_context_dispose(LLVMContextRef ctx) {
    LLVMContextDispose(ctx);
}

LLVMModuleRef avra_llvm_module_create(const char* name, LLVMContextRef ctx) {
    return LLVMModuleCreateWithNameInContext(name, ctx);
}

LLVMBuilderRef avra_llvm_create_builder(LLVMContextRef ctx) {
    return LLVMCreateBuilderInContext(ctx);
}

void avra_llvm_dispose_builder(LLVMBuilderRef b) {
    LLVMDisposeBuilder(b);
}

// ── Types ──

LLVMTypeRef avra_llvm_int1_type(LLVMContextRef ctx) {
    return LLVMInt1TypeInContext(ctx);
}

LLVMTypeRef avra_llvm_int8_type(LLVMContextRef ctx) {
    return LLVMInt8TypeInContext(ctx);
}

LLVMTypeRef avra_llvm_int32_type(LLVMContextRef ctx) {
    return LLVMInt32TypeInContext(ctx);
}

LLVMTypeRef avra_llvm_int64_type(LLVMContextRef ctx) {
    return LLVMInt64TypeInContext(ctx);
}

LLVMTypeRef avra_llvm_void_type(LLVMContextRef ctx) {
    return LLVMVoidTypeInContext(ctx);
}

LLVMTypeRef avra_llvm_pointer_type(LLVMContextRef ctx) {
    return LLVMPointerTypeInContext(ctx, 0);
}

LLVMTypeRef avra_llvm_function_type(LLVMTypeRef ret, LLVMTypeRef* params, int param_count, int is_vararg) {
    return LLVMFunctionType(ret, params, (unsigned)param_count, is_vararg);
}

// ── Type/Value arrays (heap-allocated) ──

LLVMTypeRef* avra_llvm_type_array_new(int count) {
    if (count <= 0) return (LLVMTypeRef*)calloc(1, sizeof(LLVMTypeRef));
    return (LLVMTypeRef*)calloc(count, sizeof(LLVMTypeRef));
}

void avra_llvm_type_array_set(LLVMTypeRef* arr, int idx, LLVMTypeRef ty) {
    arr[idx] = ty;
}

void avra_llvm_type_array_free(LLVMTypeRef* arr) {
    free(arr);
}

LLVMValueRef* avra_llvm_value_array_new(int count) {
    if (count <= 0) return (LLVMValueRef*)calloc(1, sizeof(LLVMValueRef));
    return (LLVMValueRef*)calloc(count, sizeof(LLVMValueRef));
}

void avra_llvm_value_array_set(LLVMValueRef* arr, int idx, LLVMValueRef val) {
    arr[idx] = val;
}

void avra_llvm_value_array_free(LLVMValueRef* arr) {
    free(arr);
}

// ── Constants ──

LLVMValueRef avra_llvm_const_int(LLVMTypeRef ty, int64_t value, int sign_extend) {
    if (!ty) {
        fprintf(stderr, "[CRASH] avra_llvm_const_int: ty is NULL (value=%lld)\n", (long long)value);
        abort();
    }
    // Safety: the bootstrap sometimes passes null or non-integer types.
    // Default to i64 (matching the everything-is-i64 model).
    if (!ty || LLVMGetTypeKind(ty) != LLVMIntegerTypeKind) {
        // The fallback keeps the context the caller's type was minted in.
        ty = LLVMInt64TypeInContext(LLVMGetTypeContext(ty));
    }
    return LLVMConstInt(ty, (unsigned long long)value, sign_extend);
}

// Whether a value is an integer constant, and that constant read
// sign-extended — two questions, so presence never spends a value.
int64_t avra_llvm_is_const_int(LLVMValueRef v) {
    return LLVMIsAConstantInt(v) != NULL;
}

int64_t avra_llvm_const_int_sext(LLVMValueRef v) {
    return LLVMConstIntGetSExtValue(v);
}

LLVMValueRef avra_llvm_const_pointer_null(LLVMTypeRef ty) {
    return LLVMConstPointerNull(ty);
}

LLVMTypeRef avra_llvm_struct_type(LLVMContextRef ctx, LLVMTypeRef* elems, int count) {
    return LLVMStructTypeInContext(ctx, elems, (unsigned)count, 0);
}

LLVMValueRef avra_llvm_get_undef(LLVMTypeRef ty) {
    return LLVMGetUndef(ty);
}

LLVMValueRef avra_llvm_build_insert_value(LLVMBuilderRef b, LLVMValueRef agg, LLVMValueRef v, int idx, const char* name) {
    return LLVMBuildInsertValue(b, agg, v, (unsigned)idx, name);
}

LLVMValueRef avra_llvm_build_extract_value(LLVMBuilderRef b, LLVMValueRef agg, int idx, const char* name) {
    return LLVMBuildExtractValue(b, agg, (unsigned)idx, name);
}

// ── Functions ──

// Mangle a logical Avra symbol name into a valid object-file symbol.
// Logical names carry module qualifiers (`@pkg::mod::Type__method`) and
// generic instantiations (`Foo<int, Bar>`), so they contain '@', ':',
// '<', '>', ',', spaces, etc. GNU ld in particular reads a leading '@'
// as the ELF symbol-version separator and rejects the whole object
// ("multiple definition of `no symbol'"). Map every byte outside
// [A-Za-z0-9_] to a "$HH" hex escape. The escape is unambiguous (source
// identifiers never contain '$', so '$' in the output always introduces
// an escape), so distinct logical names can never collide. The result
// uses only '$', hex digits and identifier chars — accepted unquoted by
// LLVM IR and as symbols by ELF, Mach-O, GNU ld and LLD alike (Swift
// likewise prefixes its Mach-O symbols with '$'). Pure-identifier names
// — every C runtime symbol, `main`, `__bs_top_level` — pass through
// unchanged. Returns a malloc'd string the caller must free.
//
// This is THE single boundary between the compiler's logical name space
// and the linker's: every symbol definition (avra_llvm_add_function /
// _add_global) and every reference (avra_llvm_get_named_function) routes
// through it, so definitions and references always agree.
static char* avra_mangle_symbol(const char* name) {
    if (!name) return NULL;
    static const char hex[] = "0123456789ABCDEF";
    size_t n = strlen(name);
    char* out = (char*)malloc(n * 3 + 1); // worst case: every byte → "$HH"
    size_t j = 0;
    for (size_t i = 0; i < n; i++) {
        unsigned char c = (unsigned char)name[i];
        if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
            (c >= '0' && c <= '9') || c == '_') {
            out[j++] = (char)c;
        } else {
            out[j++] = '$';
            out[j++] = hex[(c >> 4) & 0xF];
            out[j++] = hex[c & 0xF];
        }
    }
    out[j] = '\0';
    return out;
}

// AVRA_FRAME_POINTERS=1 makes every emitted fn keep a frame pointer, so a sampling
// profiler can unwind Avra stacks. Read once; unset leaves the emitted code unchanged.
static int frame_pointers_wanted(void) {
    static int known = -1;
    if (known < 0) {
        const char* v = getenv("AVRA_FRAME_POINTERS");
        known = v != NULL && v[0] == '1';
    }
    return known;
}

LLVMValueRef avra_llvm_add_function(LLVMModuleRef m, const char* name, LLVMTypeRef fn_type) {
    if (!fn_type) {
        fprintf(stderr, "[CRASH] avra_llvm_add_function: fn_type is NULL (name=%s)\n", name);
        abort();
    }
    char* sym = avra_mangle_symbol(name);
    // Get-or-create. Raw LLVMAddFunction silently RENAMES on collision
    // (`name.1`), so a forward declaration (extern fn) followed by the
    // definition would split into two symbols — calls bind the empty
    // declaration and the body lands in an orphan. That's a silent
    // failure; the declare-then-define pattern (e.g. the test
    // assembler's `extern fn __init_<mod>` + the module's emitted
    // init) is legitimate and must converge on ONE function.
    LLVMValueRef existing = LLVMGetNamedFunction(m, sym ? sym : name);
    if (existing) {
        LLVMTypeRef existing_ty = LLVMGlobalGetValueType(existing);
        if (existing_ty != fn_type) {
            // Bootstrap tolerance: when the EXISTING function is a
            // pure declaration (no body), the mismatch is declaration-vs-
            // declaration drift — in practice the stage binary's baked
            // predeclare table vs the (newer) source's extern decl, since
            // source-vs-source conflicts are rejected upstream by typeck
            // (F3105) before codegen runs. Under opaque pointers this ABI
            // drift is benign (proven 2026-06-11); aborting here is what
            // forced manual IR surgery during seed merges. Warn and let the
            // SOURCE's signature win: build the new declaration, repoint
            // existing uses at it (functions are ptr-typed values, so RAUW
            // is type-legal; already-emitted calls keep their own call-site
            // fn types), drop the stale declaration, take over the name.
            //
            // A mismatch where the existing function HAS a body stays
            // fatal: that's the declare-then-define pattern diverging,
            // which is a genuine compiler bug. AVRA_STRICT_EXTERN_GUARD=1
            // restores the abort for declaration drift too (forensics).
            static int strict_guard = -1;
            if (strict_guard < 0) {
                const char* env = getenv("AVRA_STRICT_EXTERN_GUARD");
                strict_guard = (env && env[0] == '1') ? 1 : 0;
            }
            int has_body = LLVMCountBasicBlocks(existing) > 0;
            if (!has_body && !strict_guard) {
                char* have = LLVMPrintTypeToString(existing_ty);
                char* want = LLVMPrintTypeToString(fn_type);
                fprintf(stderr,
                    "[warn] avra_llvm_add_function: `%s` redeclared with a different type — "
                    "tolerating declaration drift (stale predeclare vs source extern; "
                    "expected while a previous-generation seed compiles newer source)\n"
                    "       stale:  %s\n"
                    "       source: %s\n",
                    name, have ? have : "?", want ? want : "?");
                LLVMDisposeMessage(have);
                LLVMDisposeMessage(want);
                LLVMValueRef neu = LLVMAddFunction(m, "__avra_redecl_staging", fn_type);
                LLVMReplaceAllUsesWith(existing, neu);
                LLVMDeleteFunction(existing);
                LLVMSetValueName2(neu, sym ? sym : name, strlen(sym ? sym : name));
                free(sym);
                return neu;
            }
            char* have = LLVMPrintTypeToString(existing_ty);
            char* want = LLVMPrintTypeToString(fn_type);
            fprintf(stderr,
                "[CRASH] avra_llvm_add_function: `%s` redeclared with a different type\n"
                "        existing%s: %s\n"
                "        new:      %s\n",
                name, has_body ? " (defined)" : "", have ? have : "?", want ? want : "?");
            LLVMDisposeMessage(have);
            LLVMDisposeMessage(want);
            abort();
        }
        free(sym);
        return existing;
    }
    LLVMValueRef fn = LLVMAddFunction(m, sym ? sym : name, fn_type);
    free(sym);
    // A FRAME NEVER SKIPS A GUARD. A frame wider than a page is probed a
    // page at a time, so a task's overflow lands on its guard page
    // (runtime/avra_fiber.c) and never in a neighbour's stack. Frames
    // under a page are unchanged.
    LLVMAttributeRef probe = LLVMCreateStringAttribute(LLVMGetModuleContext(m), "probe-stack", 11, "inline-asm", 10);
    LLVMAddAttributeAtIndex(fn, LLVMAttributeFunctionIndex, probe);
    if (frame_pointers_wanted()) {
        LLVMAttributeRef fp = LLVMCreateStringAttribute(LLVMGetModuleContext(m), "frame-pointer", 13, "all", 3);
        LLVMAddAttributeAtIndex(fn, LLVMAttributeFunctionIndex, fp);
    }
    // A TRUTH IS ANSWERED ZERO-EXTENDED, as C answers a `bool`: the x86 fast
    // instruction selector returns an `i1` only so, and otherwise hands the
    // whole return to the slow one. No runtime row answers a truth, so no C
    // signature moves.
    if (LLVMGetReturnType(fn_type) == LLVMInt1TypeInContext(LLVMGetModuleContext(m))) {
        LLVMContextRef ctx = LLVMGetModuleContext(m);
        unsigned kind = LLVMGetEnumAttributeKindForName("zeroext", 7);
        LLVMAddAttributeAtIndex(fn, LLVMAttributeReturnIndex, LLVMCreateEnumAttribute(ctx, kind, 0));
    }
    return fn;
}

void avra_llvm_set_weak_odr(LLVMValueRef fn) {
    LLVMSetLinkage(fn, LLVMWeakODRLinkage);
}

// `cold` tells the optimizer a fn is rarely reached, `minsize` to favor
// fewer bytes over fewer cycles inside it.
static LLVMAttributeRef enum_attr(LLVMContextRef ctx, const char* name) {
    unsigned kind = LLVMGetEnumAttributeKindForName(name, strlen(name));
    return LLVMCreateEnumAttribute(ctx, kind, 0);
}

void avra_llvm_set_cold(LLVMValueRef fn) {
    LLVMContextRef ctx = LLVMGetModuleContext(LLVMGetGlobalParent(fn));
    LLVMAddAttributeAtIndex(fn, LLVMAttributeFunctionIndex, enum_attr(ctx, "cold"));
    LLVMAddAttributeAtIndex(fn, LLVMAttributeFunctionIndex, enum_attr(ctx, "minsize"));
}

// A fn that never returns: the block a call leaves is unreachable.
void avra_llvm_set_noreturn(LLVMValueRef fn) {
    LLVMContextRef ctx = LLVMGetModuleContext(LLVMGetGlobalParent(fn));
    LLVMAddAttributeAtIndex(fn, LLVMAttributeFunctionIndex, enum_attr(ctx, "noreturn"));
}

// A fn that cannot unwind: a call of it needs no unwind edge.
void avra_llvm_set_nounwind(LLVMValueRef fn) {
    LLVMContextRef ctx = LLVMGetModuleContext(LLVMGetGlobalParent(fn));
    LLVMAddAttributeAtIndex(fn, LLVMAttributeFunctionIndex, enum_attr(ctx, "nounwind"));
}

int avra_llvm_is_nounwind(LLVMValueRef fn) {
    if (!LLVMIsAFunction(fn)) { return 0; }
    unsigned kind = LLVMGetEnumAttributeKindForName("nounwind", 8);
    return LLVMGetEnumAttributeAtIndex(fn, LLVMAttributeFunctionIndex, kind) != NULL;
}

// A global the linker keeps though no code names it: `llvm.used`, grown
// by one.
static void kept_whole(LLVMModuleRef m, LLVMValueRef g) {
    LLVMTypeRef ptr = LLVMPointerTypeInContext(LLVMGetModuleContext(m), 0);
    LLVMValueRef old = LLVMGetNamedGlobal(m, "llvm.used");
    unsigned n = old ? (unsigned)LLVMGetNumOperands(LLVMGetInitializer(old)) : 0;
    LLVMValueRef* items = malloc((n + 1) * sizeof *items);
    for (unsigned i = 0; i < n; i++) items[i] = LLVMGetOperand(LLVMGetInitializer(old), i);
    items[n] = g;
    if (old) LLVMDeleteGlobal(old);
    LLVMValueRef all = LLVMConstArray2(ptr, items, n + 1);
    free(items);
    LLVMValueRef used = LLVMAddGlobal(m, LLVMTypeOf(all), "llvm.used");
    LLVMSetInitializer(used, all);
    LLVMSetLinkage(used, LLVMAppendingLinkage);
    LLVMSetSection(used, "llvm.metadata");
}

// The name every site row is added under.
#define SITE_ROW "avra.site"

// A TASK BODY'S SITE, filed as a row of the site table (avra_box.h).
// No instruction reads it, so a program pays its bytes and nothing else.
// The row is named SITE_ROW and carries no section: a module's IR is the
// same on every target, and the section is spelled where an object is
// written (`sites_placed`).
void avra_llvm_set_site(LLVMValueRef fn, const char* site) {
    LLVMModuleRef m = LLVMGetGlobalParent(fn);
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMValueRef text = LLVMConstStringInContext2(ctx, site, strlen(site), 0);
    LLVMValueRef held = LLVMAddGlobal(m, LLVMTypeOf(text), "");
    LLVMSetInitializer(held, text);
    LLVMSetGlobalConstant(held, 1);
    LLVMSetLinkage(held, LLVMPrivateLinkage);
    LLVMSetUnnamedAddress(held, LLVMGlobalUnnamedAddr);
    LLVMValueRef fields[2] = { fn, held };
    LLVMValueRef cells = LLVMConstStructInContext(ctx, fields, 2, 0);
    // Named, as every `llvm.used` member must be; the module uniques it.
    LLVMValueRef row = LLVMAddGlobal(m, LLVMTypeOf(cells), SITE_ROW);
    LLVMSetInitializer(row, cells);
    LLVMSetLinkage(row, LLVMPrivateLinkage);
    LLVMSetAlignment(row, 8);
    kept_whole(m, row);
}

static int target_is_macho(const char* triple) {
    return triple != NULL && (strstr(triple, "apple") || strstr(triple, "darwin"));
}

// A site row's section is spelled for the object format its module is
// emitted as, known only once the target is final: Mach-O names a
// segment beside the section. A row is a global the module uniqued from
// SITE_ROW (`avra.site`, `avra.site.1`, …) — no program symbol is spelled
// so, every one of those starting `av_`.
static void sites_registered(LLVMModuleRef m);
static void census_placed(LLVMModuleRef m, const char* triple);
int64_t avra_llvm_census_types(void);

static void sites_placed(LLVMModuleRef m, const char* triple) {
    const char* section = target_is_macho(triple) ? AVRA_SITES_MACHO_SEGMENT "," AVRA_SITES_MACHO_SECTION : AVRA_SITES_ELF_SECTION;
    size_t n = strlen(SITE_ROW);
    int any = 0;
    for (LLVMValueRef g = LLVMGetFirstGlobal(m); g; g = LLVMGetNextGlobal(g)) {
        size_t len = 0;
        const char* name = LLVMGetValueName2(g, &len);
        if (len >= n && strncmp(name, SITE_ROW, n) == 0 && (len == n || name[n] == '.')) {
            LLVMSetSection(g, section);
            any = 1;
        }
    }
    if (avra_llvm_census_types()) census_placed(m, triple);
    if (any && !target_is_macho(triple)) sites_registered(m);
}

// AN OBJECT THAT CARRIES SITE ROWS HANDS ITS IMAGE'S TABLE TO THE SCHEDULER AS
// THE IMAGE LOADS. A section's bounds name only the image they are linked into,
// and a program linked in layers is several images: so a constructor, reading
// the bounds its own image's link defines (hidden, weak), calls the
// scheduler's `avra_sites_register` — weak too, so an image the scheduler is
// not linked beside registers nothing. Each object of one image registers the
// same table; the scheduler keeps it once.
static void sites_registered(LLVMModuleRef m) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef ptr = LLVMPointerTypeInContext(ctx, 0);
    LLVMTypeRef i64 = LLVMInt64TypeInContext(ctx);
    if (LLVMGetNamedFunction(m, "avra.sites.registered")) return;
    LLVMValueRef bound[2];
    const char* names[2] = { "__start_" AVRA_SITES_ELF_SECTION, "__stop_" AVRA_SITES_ELF_SECTION };
    for (int i = 0; i < 2; i++) {
        LLVMValueRef g = LLVMGetNamedGlobal(m, names[i]);
        if (!g) g = LLVMAddGlobal(m, i64, names[i]);
        LLVMSetLinkage(g, LLVMExternalWeakLinkage);
        LLVMSetVisibility(g, LLVMHiddenVisibility);
        bound[i] = g;
    }
    LLVMTypeRef seats[2] = { ptr, i64 };
    LLVMTypeRef reg_ty = LLVMFunctionType(LLVMVoidTypeInContext(ctx), seats, 2, 0);
    LLVMValueRef reg = LLVMGetNamedFunction(m, "avra_sites_register");
    if (!reg) reg = LLVMAddFunction(m, "avra_sites_register", reg_ty);
    LLVMSetLinkage(reg, LLVMExternalWeakLinkage);
    LLVMValueRef fn = LLVMAddFunction(m, "avra.sites.registered", LLVMFunctionType(LLVMVoidTypeInContext(ctx), NULL, 0, 0));
    LLVMSetLinkage(fn, LLVMInternalLinkage);
    LLVMBuilderRef b = LLVMCreateBuilderInContext(ctx);
    LLVMBasicBlockRef entry = LLVMAppendBasicBlockInContext(ctx, fn, "entry");
    LLVMBasicBlockRef call = LLVMAppendBasicBlockInContext(ctx, fn, "call");
    LLVMBasicBlockRef done = LLVMAppendBasicBlockInContext(ctx, fn, "done");
    LLVMPositionBuilderAtEnd(b, entry);
    LLVMValueRef has_rows = LLVMBuildICmp(b, LLVMIntNE, bound[0], LLVMConstNull(ptr), "rows");
    LLVMValueRef has_reg = LLVMBuildICmp(b, LLVMIntNE, reg, LLVMConstNull(ptr), "reg");
    LLVMBuildCondBr(b, LLVMBuildAnd(b, has_rows, has_reg, "both"), call, done);
    LLVMPositionBuilderAtEnd(b, call);
    LLVMValueRef bytes = LLVMBuildSub(b, LLVMBuildPtrToInt(b, bound[1], i64, "stop"), LLVMBuildPtrToInt(b, bound[0], i64, "start"), "bytes");
    LLVMValueRef args[2] = { bound[0], LLVMBuildUDiv(b, bytes, LLVMConstInt(i64, sizeof(AvraSiteRow), 0), "rows") };
    LLVMBuildCall2(b, reg_ty, reg, args, 2, "");
    LLVMBuildBr(b, done);
    LLVMPositionBuilderAtEnd(b, done);
    LLVMBuildRetVoid(b);
    LLVMDisposeBuilder(b);
    // `.init_array`, which the loader runs however the image was linked: `llvm.global_ctors` is
    // emitted as `.ctors` here, run only by the crt files a compiler driver's link adds, and a
    // layer is linked without them.
    LLVMValueRef init = LLVMAddGlobal(m, ptr, "avra.sites.init");
    LLVMSetInitializer(init, fn);
    LLVMSetLinkage(init, LLVMPrivateLinkage);
    LLVMSetSection(init, ".init_array");
    LLVMSetAlignment(init, 8);
    kept_whole(m, init);
}

// Whether this build counts the boxes runtime rows mint, by type:
// AVRA_CENSUS_TYPES set and not "0". The census's own build sets it.
int64_t avra_llvm_census_types(void) {
    const char* v = getenv("AVRA_CENSUS_TYPES");
    return v && *v && strcmp(v, "0") != 0;
}

static int stores_tracked(void) { return getenv("FORGE_TRACK_STORES") != NULL; }

// THE WAYS THIS PROCESS EMITS THAT ITS ENVIRONMENT CHOOSES, one bit each: frame pointers kept, boxes
// counted by type, stores tracked, the runtime's hot leaves inlined. Each makes another object of the
// same code; read where each is read, so the key and the code agree.
int64_t avra_llvm_emit_modes(void) {
    return (int64_t)frame_pointers_wanted() | (avra_llvm_census_types() << 1) | ((int64_t)stores_tracked() << 2) |
        (avra_llvm_inlines_runtime() << 3);
}

// THE C AN OBJECT IS WRITTEN BY: this file and each header of ours it includes, as they stood when it was
// compiled. A dependency rule names an embedded file, so an edit of one compiles this again.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wc23-extensions"
static const unsigned char emitting_c[] = {
#embed "llvm_wrapper.c"
    ,
#embed "llvm_wrapper.h"
    ,
#embed "../../../../runtime/avra_box.h"
};
#pragma clang diagnostic pop

// `h` and the `len` octets at `p` as one number, eight octets a step.
static uint64_t folded(uint64_t h, const unsigned char* p, size_t len) {
    h = (h ^ len) * 0x9E3779B97F4A7C15u;
    for (size_t i = 0; i < len; i += 8) {
        uint64_t word = 0;
        memcpy(&word, p + i, len - i < 8 ? len - i : 8);
        h = (h ^ word) * 0x9E3779B97F4A7C15u;
        h ^= h >> 32;
    }
    return h;
}

// WHAT EMITS AN OBJECT HERE, as one number: the C above, the hot leaves it inlines, the LLVM linked, and the
// ways the environment chooses. Never the whole compiler, whose other code no object reads.
int64_t avra_llvm_emitter(void) {
    unsigned version[3];
    LLVMGetVersion(&version[0], &version[1], &version[2]);
    int64_t modes = avra_llvm_emit_modes();
    uint64_t h = folded(0, emitting_c, sizeof emitting_c);
    h = folded(h, avra_hot_bc, avra_hot_bc_len);
    h = folded(h, (const unsigned char*)version, sizeof version);
    return (int64_t)folded(h, (const unsigned char*)&modes, sizeof modes);
}

// THE CENSUS'S PER-SITE RECORDS (AvraCensusRow, avra_box.h). A counted site owns a record — what it
// counted, the bytes it was charged, what it counts, its label and the fn it stands in — and bumps it
// in place: no call and no table probe where it stands. A record carries the census's metadata kind,
// which places it in the census's section where an object is written (`census_placed`); the runtime
// reads the section at exit.
static unsigned census_kind(LLVMContextRef ctx) { return LLVMGetMDKindIDInContext(ctx, "avra.census", 11); }

// A count bumped in place. VOLATILE, so no pass drops a record only its own site reads and writes.
static void bumped(LLVMBuilderRef b, LLVMTypeRef i64, LLVMValueRef at, LLVMValueRef by) {
    LLVMValueRef was = LLVMBuildLoad2(b, i64, at, "census.was");
    LLVMSetVolatile(was, 1);
    LLVMSetVolatile(LLVMBuildStore(b, LLVMBuildAdd(b, was, by, "census.now"), at), 1);
}

// The runtime's word named `name`, declared in `m` once.
static LLVMValueRef runtime_word(LLVMModuleRef m, const char* name) {
    LLVMValueRef g = LLVMGetNamedGlobal(m, name);
    return g ? g : LLVMAddGlobal(m, LLVMInt64TypeInContext(LLVMGetModuleContext(m)), name);
}

// This site's record of `kind`, labelled, bumped by one — and, `charged`, by the bytes of the box the
// runtime minted last — unless the census's quiet mark stands, when it counts nothing.
static void census_counted(LLVMBuilderRef b, LLVMModuleRef m, const char* label, int64_t kind, int charged) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef ptr = LLVMPointerTypeInContext(ctx, 0);
    LLVMTypeRef i64 = LLVMInt64TypeInContext(ctx);
    LLVMValueRef text = LLVMConstStringInContext2(ctx, label, strlen(label), 0);
    LLVMValueRef held = LLVMAddGlobal(m, LLVMTypeOf(text), "census.label");
    LLVMSetInitializer(held, text);
    LLVMSetGlobalConstant(held, 1);
    LLVMSetLinkage(held, LLVMPrivateLinkage);
    LLVMSetUnnamedAddress(held, LLVMGlobalUnnamedAddr);
    LLVMTypeRef seats[5] = { i64, i64, i64, ptr, ptr };
    LLVMTypeRef row_ty = LLVMStructTypeInContext(ctx, seats, 5, 0);
    LLVMValueRef fields[5] = {
        LLVMConstInt(i64, 0, 0), LLVMConstInt(i64, 0, 0), LLVMConstInt(i64, (unsigned long long)kind, 0), held,
        LLVMGetBasicBlockParent(LLVMGetInsertBlock(b)),
    };
    LLVMValueRef row = LLVMAddGlobal(m, row_ty, "census.row");
    LLVMSetInitializer(row, LLVMConstStructInContext(ctx, fields, 5, 0));
    LLVMSetLinkage(row, LLVMPrivateLinkage);
    LLVMSetAlignment(row, 8);
    LLVMGlobalSetMetadata(row, census_kind(ctx), LLVMMDNodeInContext2(ctx, NULL, 0));
    LLVMValueRef loud = LLVMBuildICmp(b, LLVMIntEQ, LLVMBuildLoad2(b, i64, runtime_word(m, "g_census_quiet_depth"), "census.quiet"),
                                      LLVMConstInt(i64, 0, 0), "census.loud");
    bumped(b, i64, LLVMBuildStructGEP2(b, row_ty, row, 0, "census.made"), LLVMBuildZExt(b, loud, i64, "census.one"));
    if (!charged) return;
    LLVMValueRef last = LLVMBuildLoad2(b, i64, runtime_word(m, "avra_census_last_bytes"), "census.last");
    bumped(b, i64, LLVMBuildStructGEP2(b, row_ty, row, 1, "census.bytes"),
           LLVMBuildSelect(b, loud, last, LLVMConstInt(i64, 0, 0), "census.charged"));
}

// Every census record of `m` placed in the census's section, spelled for the object format its
// module is emitted as.
static void census_placed(LLVMModuleRef m, const char* triple) {
    const char* section = target_is_macho(triple) ? AVRA_CENSUS_MACHO_SEGMENT "," AVRA_CENSUS_MACHO_SECTION : AVRA_CENSUS_ELF_SECTION;
    unsigned kind = census_kind(LLVMGetModuleContext(m));
    for (LLVMValueRef g = LLVMGetFirstGlobal(m); g; g = LLVMGetNextGlobal(g)) {
        size_t n = 0;
        LLVMValueMetadataEntry* marks = LLVMGlobalCopyAllMetadata(g, &n);
        for (unsigned i = 0; i < (unsigned)n; i++) {
            if (LLVMValueMetadataEntriesGetKind(marks, i) == kind) LLVMSetSection(g, section);
        }
        if (marks) LLVMDisposeValueMetadataEntries(marks);
    }
}

// The box a runtime row just minted, counted where it was minted by its label.
void avra_llvm_build_census_box(LLVMBuilderRef b, LLVMModuleRef m, const char* label) {
    census_counted(b, m, label, AVRA_CENSUS_BOX, 1);
}

// The runtime row the next call reaches, counted where it is called by its name.
void avra_llvm_build_census_row(LLVMBuilderRef b, LLVMModuleRef m, const char* label) {
    census_counted(b, m, label, AVRA_CENSUS_ROWCALL, 0);
}

LLVMValueRef avra_llvm_get_named_function(LLVMModuleRef m, const char* name) {
    char* sym = avra_mangle_symbol(name);
    LLVMValueRef fn = LLVMGetNamedFunction(m, sym ? sym : name);
    free(sym);
    return fn;
}

// Whether `m` already holds a function named `name`, declared or defined.
int64_t avra_llvm_has_named_function(LLVMModuleRef m, const char* name) {
    return avra_llvm_get_named_function(m, name) != NULL;
}

LLVMValueRef avra_llvm_get_param(LLVMValueRef f, int index) {
    return LLVMGetParam(f, (unsigned)index);
}

LLVMTypeRef avra_llvm_fn_type_of(LLVMValueRef fn_val) {
    if (!fn_val) {
        fprintf(stderr, "[CRASH] avra_llvm_fn_type_of: fn_val is NULL\n");
        abort();
    }
    return LLVMGlobalGetValueType(fn_val);
}

/* the answer type a function was declared with */
LLVMTypeRef avra_llvm_return_type_of(LLVMValueRef fn_val) {
    return LLVMGetReturnType(avra_llvm_fn_type_of(fn_val));
}

/* the type a value has: one per context, so two are the same type exactly when they are equal */
LLVMTypeRef avra_llvm_type_of(LLVMValueRef v) {
    return LLVMTypeOf(v);
}

// ── Globals ──

// ── Basic blocks ──

LLVMBasicBlockRef avra_llvm_append_basic_block(LLVMContextRef ctx, LLVMValueRef fn_val, const char* name) {
    return LLVMAppendBasicBlockInContext(ctx, fn_val, name);
}

void avra_llvm_position_at_end(LLVMBuilderRef b, LLVMBasicBlockRef bb) {
    LLVMPositionBuilderAtEnd(b, bb);
}

LLVMBasicBlockRef avra_llvm_get_insert_block(LLVMBuilderRef b) {
    return LLVMGetInsertBlock(b);
}

// ── Integer arithmetic ──

LLVMValueRef avra_llvm_build_add(LLVMBuilderRef b, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildAdd(b, lhs, rhs, name);
}

LLVMValueRef avra_llvm_build_sub(LLVMBuilderRef b, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildSub(b, lhs, rhs, name);
}

LLVMValueRef avra_llvm_build_mul(LLVMBuilderRef b, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildMul(b, lhs, rhs, name);
}

LLVMValueRef avra_llvm_build_sdiv(LLVMBuilderRef b, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildSDiv(b, lhs, rhs, name);
}

LLVMValueRef avra_llvm_build_srem(LLVMBuilderRef b, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildSRem(b, lhs, rhs, name);
}

// ── Bitwise ──

LLVMValueRef avra_llvm_build_and(LLVMBuilderRef b, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildAnd(b, lhs, rhs, name);
}

LLVMValueRef avra_llvm_build_or(LLVMBuilderRef b, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildOr(b, lhs, rhs, name);
}

/* ── The FLOAT seam. A double lives in its own register file, so a
   float value never rides an integer instruction — the builders are
   separate on purpose and mixing them is silently wrong. */
LLVMTypeRef avra_llvm_double_type(LLVMContextRef ctx) { return LLVMDoubleTypeInContext(ctx); }

/* A float CONSTANT arrives as its IEEE-754 BIT PATTERN in an int64,
   because the compiler that emits it is written in a language whose
   own source holds no float value. The reinterpretation is exact. */
LLVMValueRef avra_llvm_const_double_bits(LLVMContextRef ctx, int64_t bits) {
    double d;
    memcpy(&d, &bits, sizeof d);
    return LLVMConstReal(LLVMDoubleTypeInContext(ctx), d);
}

LLVMValueRef avra_llvm_build_fadd(LLVMBuilderRef b, LLVMValueRef l, LLVMValueRef r, const char* n) { return LLVMBuildFAdd(b, l, r, n); }
LLVMValueRef avra_llvm_build_fsub(LLVMBuilderRef b, LLVMValueRef l, LLVMValueRef r, const char* n) { return LLVMBuildFSub(b, l, r, n); }
LLVMValueRef avra_llvm_build_fmul(LLVMBuilderRef b, LLVMValueRef l, LLVMValueRef r, const char* n) { return LLVMBuildFMul(b, l, r, n); }
LLVMValueRef avra_llvm_build_fdiv(LLVMBuilderRef b, LLVMValueRef l, LLVMValueRef r, const char* n) { return LLVMBuildFDiv(b, l, r, n); }

/* An ORDERED comparison: NaN answers false to every one, which is
   IEEE-754's rule and not ours to soften. */
LLVMValueRef avra_llvm_build_fcmp(LLVMBuilderRef b, int pred, LLVMValueRef l, LLVMValueRef r, const char* n) {
    return LLVMBuildFCmp(b, (LLVMRealPredicate)pred, l, r, n);
}

LLVMValueRef avra_llvm_build_xor(LLVMBuilderRef b, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildXor(b, lhs, rhs, name);
}

LLVMValueRef avra_llvm_build_shl(LLVMBuilderRef b, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildShl(b, lhs, rhs, name);
}

LLVMValueRef avra_llvm_build_ashr(LLVMBuilderRef b, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildAShr(b, lhs, rhs, name);
}

LLVMValueRef avra_llvm_build_not(LLVMBuilderRef b, LLVMValueRef val, const char* name) {
    return LLVMBuildNot(b, val, name);
}

/// The evaluator's ToInt: the int a float takes under `mode`, the code
/// `rounding_code` gives: 0 floor, 1 ceil, 2 nearest (ties away from zero),
/// 3 trunc. The caller has checked the float is in range.
int64_t avra_float_to_int_raw(int64_t bits, int64_t mode) {
    double d;
    memcpy(&d, &bits, sizeof d);
    switch (mode) {
        case 0: return (int64_t)floor(d);
        case 1: return (int64_t)ceil(d);
        case 2: return (int64_t)round(d);
        default: return (int64_t)trunc(d);
    }
}

/// The evaluator's ToFloat: an int's nearest double (ties to even), as bits.
int64_t avra_int_to_float_raw(int64_t n) {
    double d = (double)n;
    int64_t bits;
    memcpy(&bits, &d, sizeof bits);
    return bits;
}

/// An i64 converted to its nearest double, inline.
LLVMValueRef avra_llvm_build_to_float(LLVMBuilderRef b, LLVMValueRef val, const char* name) {
    LLVMContextRef ctx = LLVMGetTypeContext(LLVMTypeOf(val));
    return LLVMBuildSIToFP(b, val, LLVMDoubleTypeInContext(ctx), name);
}

/// A float rounded by `mode` (the code `rounding_code` gives) and converted
/// to an i64: the LLVM rounding intrinsic, then the convert. Both inline.
LLVMValueRef avra_llvm_build_to_int(LLVMBuilderRef b, LLVMValueRef val, int64_t mode, const char* name) {
    static const char* const intrinsics[] = {
        "llvm.floor.f64", "llvm.ceil.f64", "llvm.round.f64", "llvm.trunc.f64",
    };
    LLVMContextRef ctx = LLVMGetTypeContext(LLVMTypeOf(val));
    LLVMTypeRef f64 = LLVMDoubleTypeInContext(ctx);
    LLVMTypeRef fty = LLVMFunctionType(f64, &f64, 1, 0);
    LLVMModuleRef m = LLVMGetGlobalParent(LLVMGetBasicBlockParent(LLVMGetInsertBlock(b)));
    const char* sym = intrinsics[mode];
    LLVMValueRef fn = LLVMGetNamedFunction(m, sym);
    if (!fn) fn = LLVMAddFunction(m, sym, fty);
    LLVMValueRef rounded = LLVMBuildCall2(b, fty, fn, &val, 1, "");
    return LLVMBuildFPToSI(b, rounded, LLVMInt64TypeInContext(ctx), name);
}

// ── Comparison ──

LLVMValueRef avra_llvm_build_icmp(LLVMBuilderRef b, int pred, LLVMValueRef lhs, LLVMValueRef rhs, const char* name) {
    return LLVMBuildICmp(b, (LLVMIntPredicate)pred, lhs, rhs, name);
}

// ── Float arithmetic ──

// ── Casts ──

LLVMValueRef avra_llvm_build_zext(LLVMBuilderRef b, LLVMValueRef val, LLVMTypeRef dest_ty, const char* name) {
    return LLVMBuildZExt(b, val, dest_ty, name);
}

/* The SIGNED widening. `avra_llvm_cast_to_type` REFUSES to widen at
   all — it traps and names these two builders — because only the
   caller knows the sign. This is the half a caller reaches for when
   its declaration said `i32`; `build_zext` is the `u32` half.

   Neither existed while `cast_to_type` zero-extended everything, and
   that is the whole finding said from the other side: the wrapper was
   written by someone who only ever needed to widen unsigned things,
   and nothing recorded that until a signed width needed the twin. */
LLVMValueRef avra_llvm_build_sext(LLVMBuilderRef b, LLVMValueRef val, LLVMTypeRef dest_ty, const char* name) {
    return LLVMBuildSExt(b, val, dest_ty, name);
}

/* The narrowing an extern's declared width asks for at an argument. */
LLVMValueRef avra_llvm_build_trunc(LLVMBuilderRef b, LLVMValueRef val, LLVMTypeRef dest_ty, const char* name) {
    return LLVMBuildTrunc(b, val, dest_ty, name);
}

// Validate name: if it doesn't start with a letter or underscore, it's a
// corrupted pointer value being used as a name. Use a deterministic fallback.
static const char* safe_name(const char* name, const char* fallback) {
    if (!name) return fallback;
    char c = name[0];
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' || c == '.') return name;
    return fallback;
}

LLVMValueRef avra_llvm_build_ptr_to_int(LLVMBuilderRef b, LLVMValueRef val, LLVMTypeRef dest_ty, const char* name) {
    return LLVMBuildPtrToInt(b, val, dest_ty, safe_name(name, "p2i"));
}

LLVMValueRef avra_llvm_build_int_to_ptr(LLVMBuilderRef b, LLVMValueRef val, LLVMTypeRef dest_ty, const char* name) {
    return LLVMBuildIntToPtr(b, val, dest_ty, safe_name(name, "i2p"));
}

/* A REINTERPRETATION, never a conversion: a double and the i64 word a
   container slot keeps it in are the same bits, and a conversion would
   change the number. Its two directions are `worded` and the result
   coercion in `call_rt_value`, and a value that goes in one way and
   comes back the other is the defect that pair exists to prevent. */
LLVMValueRef avra_llvm_build_bitcast(LLVMBuilderRef b, LLVMValueRef val, LLVMTypeRef dest_ty, const char* name) {
    return LLVMBuildBitCast(b, val, dest_ty, safe_name(name, "bc"));
}

// ── Memory ──

LLVMValueRef avra_llvm_build_alloca(LLVMBuilderRef b, LLVMTypeRef ty, const char* name) {
    if (!ty) {
        fprintf(stderr, "[CRASH] avra_llvm_build_alloca: ty is NULL (name=%s)\n", name);
        abort();
    }
    // Always place allocas in the entry block for correctness.
    LLVMBasicBlockRef current_bb = LLVMGetInsertBlock(b);
    LLVMValueRef fn = LLVMGetBasicBlockParent(current_bb);
    LLVMBasicBlockRef entry = LLVMGetEntryBasicBlock(fn);
    LLVMValueRef first_inst = LLVMGetFirstInstruction(entry);

    LLVMBuilderRef entry_builder = LLVMCreateBuilderInContext(LLVMGetTypeContext(ty));
    if (first_inst) {
        LLVMPositionBuilderBefore(entry_builder, first_inst);
    } else {
        LLVMPositionBuilderAtEnd(entry_builder, entry);
    }
    LLVMValueRef alloca = LLVMBuildAlloca(entry_builder, ty, name);
    // Zero-init every pointer-typed local at creation (zm77 + merge
    // follow-up). The declaration-site store may sit in a loop or
    // conditional block that never executes at runtime; any later read
    // of the slot (scope-exit RC cleanup, a binding consumed on a path
    // that skipped its init) would otherwise see stack garbage — which
    // surfaced as phantom releases freeing live AST nodes and as
    // garbage pointers stored into AST fields (layout-sensitive
    // "unmatched tag" crashes). The store lands immediately after the
    // alloca at the top of the entry block, provably before every
    // value store on every path. Definite-initialization analysis
    // (rcsf.5) is the long-term replacement for this blanket guard.
    if (LLVMGetTypeKind(ty) == LLVMPointerTypeKind) {
        LLVMBuildStore(entry_builder, LLVMConstNull(ty), alloca);
    }
    // A struct-typed cell needs the same zeroing, whole, padding
    // included: `avra_cell_release` reads the cell's first word raw,
    // and a per-field `LLVMConstNull` store leaves inter-field padding
    // (an i1 tag's alignment gap before the pointer that follows it)
    // untouched — read as that pointer, on a settle before the seed
    // store ever writes it.
    if (LLVMGetTypeKind(ty) == LLVMStructTypeKind) {
        LLVMBuildMemSet(
            entry_builder,
            alloca,
            LLVMConstInt(LLVMInt8TypeInContext(LLVMGetTypeContext(ty)), 0, 0),
            LLVMSizeOf(ty),
            8
        );
    }
    LLVMDisposeBuilder(entry_builder);
    return alloca;
}

LLVMValueRef avra_llvm_build_load(LLVMBuilderRef b, LLVMTypeRef ty, LLVMValueRef ptr_val, const char* name) {
    if (!ty) {
        fprintf(stderr, "[CRASH] avra_llvm_build_load: ty is NULL (name=%s)\n", name);
        abort();
    }
    LLVMValueRef load = LLVMBuildLoad2(b, ty, ptr_val, name);
    // Force align 8 for i64 loads to avoid optimizer miscompiles.
    LLVMSetAlignment(load, 8);
    return load;
}

// A RUNTIME FLAG IS SHARED across the scheduler's threads, so its load
// is atomic: a plain load may be hoisted out of the loop whose back-edge
// reads it, and the written byte would then never be seen again. The
// ordering matches the runtime's own `__atomic_load_n(..., RELAXED)`.
LLVMValueRef avra_llvm_build_load_atomic(LLVMBuilderRef b, LLVMTypeRef ty, LLVMValueRef ptr_val, const char* name) {
    if (!ty) {
        fprintf(stderr, "[CRASH] avra_llvm_build_load_atomic: ty is NULL (name=%s)\n", name);
        abort();
    }
    LLVMValueRef load = LLVMBuildLoad2(b, ty, ptr_val, name);
    LLVMSetOrdering(load, LLVMAtomicOrderingMonotonic);
    return load;
}

// Emit a CALL to avra_track_store_i64/ptr that logs and performs the store.
// Falls back to raw store if the tracking function isn't available.
static LLVMValueRef tracked_store_or_raw(LLVMBuilderRef b, LLVMValueRef val, LLVMValueRef ptr_val) {
    if (!stores_tracked()) {
        LLVMValueRef store = LLVMBuildStore(b, val, ptr_val);
        LLVMSetAlignment(store, 8);
        return store;
    }
    LLVMBasicBlockRef bb = LLVMGetInsertBlock(b);
    LLVMValueRef fn = LLVMGetBasicBlockParent(bb);
    LLVMModuleRef mod = LLVMGetGlobalParent(fn);
    LLVMContextRef lc = LLVMGetModuleContext(mod);
    LLVMTypeRef i64t = LLVMInt64TypeInContext(lc);
    LLVMTypeRef pt = LLVMPointerTypeInContext(lc, 0);
    LLVMTypeRef val_ty = LLVMTypeOf(val);
    LLVMTypeKind kind = LLVMGetTypeKind(val_ty);
    const char* fn_name;
    LLVMTypeRef arg1_ty;
    if (kind == LLVMPointerTypeKind) {
        fn_name = "avra_track_store_ptr";
        arg1_ty = pt;
    } else if (kind == LLVMIntegerTypeKind && LLVMGetIntTypeWidth(val_ty) == 64) {
        fn_name = "avra_track_store_i64";
        arg1_ty = i64t;
    } else {
        // Types we don't track (i1, f64, etc.) — raw store
        LLVMValueRef store = LLVMBuildStore(b, val, ptr_val);
        LLVMSetAlignment(store, 8);
        return store;
    }
    LLVMValueRef tracker = LLVMGetNamedFunction(mod, fn_name);
    if (!tracker) {
        LLVMTypeRef params[] = { pt, arg1_ty };
        LLVMTypeRef ft = LLVMFunctionType(LLVMVoidTypeInContext(lc), params, 2, 0);
        tracker = LLVMAddFunction(mod, fn_name, ft);
    }
    LLVMTypeRef params[] = { pt, arg1_ty };
    LLVMTypeRef ft = LLVMFunctionType(LLVMVoidTypeInContext(lc), params, 2, 0);
    LLVMValueRef args[] = { ptr_val, val };
    LLVMBuildCall2(b, ft, tracker, args, 2, "");
    return NULL;
}

LLVMValueRef avra_llvm_build_store(LLVMBuilderRef b, LLVMValueRef val, LLVMValueRef ptr_val) {
    LLVMValueRef r = tracked_store_or_raw(b, val, ptr_val);
    return r;
}

// ── Static data ──
// Every pointer a program holds carries the runtime's header
// (runtime/avra_box.h), and data laid out here is no exception: a
// string constant, a settled list, record, enum or map. Each is a
// private global whose first sixteen bytes ARE the header, kind
// immortal — retain and release read it and never write, so a
// string stays constant; an array's marks are read at clone and its
// index built at first lookup, so those globals are writable. The
// layouts mirror avra_box.h's structs field for field, which the
// asserts pin: a field added there fails here rather than shifting
// what the runtime reads.
_Static_assert(sizeof(Header) == 16, "the header is sixteen bytes before every payload");
_Static_assert(offsetof(AvraArray, cap) == 0 && offsetof(AvraArray, len) == 8 && offsetof(AvraArray, data) == 16 &&
               offsetof(AvraArray, marks) == 24 && offsetof(AvraArray, site) == 32 && sizeof(AvraArray) == 40,
               "the static array layout mirrors AvraArray");
_Static_assert(offsetof(AvraMap, keys) == 0 && offsetof(AvraMap, vals) == 8 && offsetof(AvraMap, index) == 16 &&
               offsetof(AvraMap, icap) == 24 && offsetof(AvraMap, key_class) == 32 && sizeof(AvraMap) == 40,
               "the static map layout mirrors AvraMap");

// The header as constant fields: tag, kind, count, length.
static LLVMValueRef header_const(LLVMContextRef ctx, int32_t kind, uint32_t len) {
    LLVMTypeRef i32 = LLVMInt32TypeInContext(ctx);
    LLVMValueRef fields[4] = {
        LLVMConstInt(i32, AVRA_TAG, 0),
        LLVMConstInt(i32, (unsigned long long)kind, 1),
        LLVMConstInt(i32, 0, 0),
        LLVMConstInt(i32, len, 0),
    };
    return LLVMConstStructInContext(ctx, fields, 4, 0);
}

// A headered global, sixteen-aligned so the payload is too — what
// lets the runtime refuse an unaligned scalar before reading
// anything. Answers the PAYLOAD's address, sixteen bytes in.
static LLVMValueRef headered_global(LLVMModuleRef m, LLVMValueRef init, const char* name, int constant) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMValueRef g = LLVMAddGlobal(m, LLVMTypeOf(init), name);
    LLVMSetInitializer(g, init);
    LLVMSetGlobalConstant(g, constant);
    LLVMSetLinkage(g, LLVMPrivateLinkage);
    LLVMSetUnnamedAddress(g, LLVMGlobalUnnamedAddr);
    LLVMSetAlignment(g, 16);
    LLVMValueRef offset = LLVMConstInt(LLVMInt64TypeInContext(ctx), 16, 0);
    return LLVMConstInBoundsGEP2(LLVMInt8TypeInContext(ctx), g, &offset, 1);
}

// A text constant: the header says STATIC and carries the LENGTH,
// so `.length` on a literal is a load. THE LENGTH IS HANDED IN, never
// measured: a settled string holds a NUL all the way, and `strlen`
// would end the constant at it while the evaluator kept the rest.
LLVMValueRef avra_llvm_global_text(LLVMModuleRef m, const char* s, int64_t len, const char* name) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMValueRef fields[2] = { header_const(ctx, KIND_STATIC, (uint32_t)len), LLVMConstStringInContext(ctx, s, (unsigned)len, 0) };
    return headered_global(m, LLVMConstStructInContext(ctx, fields, 2, 0), name, 1);
}

LLVMValueRef avra_llvm_build_text(LLVMBuilderRef b, const char* s, int64_t len, const char* name) {
    return avra_llvm_global_text(LLVMGetGlobalParent(LLVMGetBasicBlockParent(LLVMGetInsertBlock(b))), s, len, name);
}

// ONE GLOBAL PER DISTINCT TEXT where only its ADDRESS is read. The name is the
// text's length and a 128-bit digest (two independently seeded FNV-1a folds), so
// identical text is ONE box and the name's size is fixed whatever the text's — the
// linker caps a symbol's length. The name is stripped from the artifact. A
// `.Octets` BOX is NOT interned — its siblings reference it BY the static's own
// name, so that name must stand.
static uint64_t fold64(const char* s, size_t n, uint64_t h, uint64_t prime) {
    for (size_t i = 0; i < n; i++) h = (h ^ (unsigned char)s[i]) * prime;
    return h;
}

LLVMValueRef avra_llvm_intern_text(LLVMModuleRef m, const char* s, int64_t len) {
    size_t n = (size_t)(len > 0 ? len : 0);
    char name[6 + 16 + 32 + 1];
    snprintf(name, sizeof name, ".istr.%016llx%016llx%016llx", (unsigned long long)n,
             (unsigned long long)fold64(s, n, 0xcbf29ce484222325ULL, 0x100000001b3ULL),
             (unsigned long long)fold64(s, n, 0x84222325cbf29ce4ULL, 0x1000193a5c3b7ULL));
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMValueRef g = LLVMGetNamedGlobal(m, name);
    LLVMValueRef payload;
    if (g) {
        LLVMValueRef offset = LLVMConstInt(LLVMInt64TypeInContext(ctx), 16, 0);
        payload = LLVMConstInBoundsGEP2(LLVMInt8TypeInContext(ctx), g, &offset, 1);
    } else {
        payload = avra_llvm_global_text(m, s, len, name);
    }
    return payload;
}

LLVMValueRef avra_llvm_build_interned_text(LLVMBuilderRef b, const char* s, int64_t len) {
    return avra_llvm_intern_text(LLVMGetGlobalParent(LLVMGetBasicBlockParent(LLVMGetInsertBlock(b))), s, len);
}

// A slot array laid out whole: the header, the AvraArray, then its
// cells and their marks in one buffer, the way the runtime
// allocates one. A cell arrives as an i64 or as a POINTER constant
// (a string, another static box) — a pointer stored as its word —
// with the mark the compiler gives it, exactly what a pack at run
// time would write. The
// buffer is addressed from the global itself, so one global is the
// whole box.
// ONE 64-BIT CELL AS TWO 32-BIT WORDS, for a target whose pointers are four
// bytes wide. A cell is `{low, high}` little-endian, so the runtime's
// `int64_t` view reads the same word either way; a pointer cell is its own
// 32-bit address in the low half, which is the only encoding a wasm data
// relocation can carry — `ptrtoint ptr to i64` in a static initializer has
// none, because the relocation is 32 bits wide.
static LLVMValueRef cell_word32(LLVMContextRef ctx, LLVMValueRef v, int pointer) {
    LLVMTypeRef i32 = LLVMInt32TypeInContext(ctx);
    LLVMValueRef lo, hi;
    if (pointer) {
        lo = LLVMConstPtrToInt(v, i32);
        hi = LLVMConstInt(i32, 0, 0);
    } else {
        // the split reads a CONSTANT's bits; a non-constant here is a defect,
        // not a value to reinterpret
        if (LLVMGetTypeKind(LLVMTypeOf(v)) != LLVMIntegerTypeKind) {
            avra_trap("a static cell is neither a pointer constant nor an integer constant");
        }
        unsigned long long w = (unsigned long long)LLVMConstIntGetZExtValue(v);
        lo = LLVMConstInt(i32, w & 0xffffffffull, 0);
        hi = LLVMConstInt(i32, w >> 32, 0);
    }
    return LLVMConstStructInContext(ctx, (LLVMValueRef[]){ lo, hi }, 2, 0);
}

LLVMValueRef avra_llvm_static_array(LLVMModuleRef m, const char* name, LLVMValueRef* cells, LLVMValueRef* given_marks, int n) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef i8 = LLVMInt8TypeInContext(ctx);
    LLVMTypeRef i32 = LLVMInt32TypeInContext(ctx);
    LLVMTypeRef i64 = LLVMInt64TypeInContext(ctx);
    LLVMTypeRef ptr = LLVMPointerTypeInContext(ctx, 0);
    // THE TARGET'S POINTER WIDTH decides the cell encoding, read from the
    // module's own data layout, never the compiler's `sizeof`
    LLVMTargetDataRef td = LLVMGetModuleDataLayout(m);
    int ptr32 = td != NULL && LLVMPointerSize(td) == 4;
    LLVMTypeRef cell_ty = ptr32 ? LLVMStructTypeInContext(ctx, (LLVMTypeRef[]){ i32, i32 }, 2, 0) : i64;
    LLVMValueRef* words = (LLVMValueRef*)malloc(sizeof(LLVMValueRef) * (size_t)(n > 0 ? n : 1));
    LLVMValueRef* marks = (LLVMValueRef*)malloc(sizeof(LLVMValueRef) * (size_t)(n > 0 ? n : 1));
    // each cell's mark is the compiler's (`slot_mark`), never guessed
    // from the constant's type: an absent nullable int is a plain zero
    for (int i = 0; i < n; i++) {
        int pointer = LLVMGetTypeKind(LLVMTypeOf(cells[i])) == LLVMPointerTypeKind;
        if (ptr32) words[i] = cell_word32(ctx, cells[i], pointer);
        else words[i] = pointer ? LLVMConstPtrToInt(cells[i], i64) : cells[i];
        marks[i] = given_marks[i];
    }
    LLVMTypeRef cells_ty = LLVMArrayType2(cell_ty, (uint64_t)n);
    LLVMTypeRef marks_ty = LLVMArrayType2(i8, (uint64_t)n);
    LLVMTypeRef box_ty = LLVMStructTypeInContext(ctx, (LLVMTypeRef[]){ i64, i64, ptr, ptr, ptr }, 5, 0);
    LLVMTypeRef whole_ty = LLVMStructTypeInContext(ctx, (LLVMTypeRef[]){ LLVMTypeOf(header_const(ctx, 0, 0)), box_ty, cells_ty, marks_ty }, 4, 0);
    LLVMValueRef g = LLVMAddGlobal(m, whole_ty, name);
    LLVMValueRef zero = LLVMConstInt(i32, 0, 0);
    LLVMValueRef at_cells[2] = { zero, LLVMConstInt(i32, 2, 0) };
    LLVMValueRef at_marks[2] = { zero, LLVMConstInt(i32, 3, 0) };
    LLVMValueRef box_fields[5] = {
        LLVMConstInt(i64, (unsigned long long)n, 0),
        LLVMConstInt(i64, (unsigned long long)n, 0),
        LLVMConstInBoundsGEP2(whole_ty, g, at_cells, 2),
        LLVMConstInBoundsGEP2(whole_ty, g, at_marks, 2),
        LLVMConstPointerNull(ptr),
    };
    uint32_t box_bytes = ptr32 ? (uint32_t)LLVMABISizeOfType(td, box_ty) : (uint32_t)sizeof(AvraArray);
    LLVMValueRef fields[4] = {
        header_const(ctx, KIND_IMMORTAL(KIND_ARRAY), box_bytes),
        LLVMConstStructInContext(ctx, box_fields, 5, 0),
        LLVMConstArray2(cell_ty, words, (uint64_t)n),
        LLVMConstArray2(i8, marks, (uint64_t)n),
    };
    LLVMSetInitializer(g, LLVMConstStructInContext(ctx, fields, 4, 0));
    LLVMSetLinkage(g, LLVMPrivateLinkage);
    LLVMSetAlignment(g, 16);
    free(words);
    free(marks);
    LLVMValueRef offset = LLVMConstInt(i64, 16, 0);
    return LLVMConstInBoundsGEP2(i8, g, &offset, 1);
}

// A text-keyed map laid out whole over its two static arrays; the index is
// left UNBUILT (capacity zero) for the runtime to hash on first use.
LLVMValueRef avra_llvm_static_map(LLVMModuleRef m, const char* name, LLVMValueRef keys, LLVMValueRef vals) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef i64 = LLVMInt64TypeInContext(ctx);
    LLVMTypeRef ptr = LLVMPointerTypeInContext(ctx, 0);
    LLVMValueRef map_fields[5] = { keys, vals, LLVMConstPointerNull(ptr), LLVMConstInt(i64, 0, 0), LLVMConstInt(i64, AVRA_KEYS_TEXT, 0) };
    // the target's own size, not the compiler's: a wasm32 AvraMap is smaller
    LLVMTypeRef map_ty = LLVMStructTypeInContext(ctx, (LLVMTypeRef[]){ ptr, ptr, ptr, i64, i64 }, 5, 0);
    LLVMTargetDataRef td = LLVMGetModuleDataLayout(m);
    uint32_t map_bytes = td != NULL && LLVMPointerSize(td) == 4 ? (uint32_t)LLVMABISizeOfType(td, map_ty) : (uint32_t)sizeof(AvraMap);
    LLVMValueRef fields[2] = {
        header_const(ctx, KIND_IMMORTAL(KIND_MAP), map_bytes),
        LLVMConstStructInContext(ctx, map_fields, 5, 0),
    };
    return headered_global(m, LLVMConstStructInContext(ctx, fields, 2, 0), name, 0);
}

// A headered global another module lays out, declared here so a read
// finds it by name; its payload stands 16 bytes in, as every one's does.
// A static's name is a logical one, so a global modules share wears it as
// the linker's (`avra_mangle_symbol`), as a fn's does.
void avra_llvm_static_declared(LLVMModuleRef m, const char* name) {
    char* linked = avra_mangle_symbol(name);
    if (!LLVMGetNamedGlobal(m, linked)) {
        LLVMValueRef g = LLVMAddGlobal(m, LLVMInt8TypeInContext(LLVMGetModuleContext(m)), linked);
        LLVMSetLinkage(g, LLVMExternalLinkage);
    }
    free(linked);
}

// A headered global laid out here, made the other modules' to read under
// the linker's name for it.
void avra_llvm_static_shared(LLVMModuleRef m, const char* name) {
    LLVMValueRef g = LLVMGetNamedGlobal(m, name);
    if (!g) { avra_trap("compiler defect: a shared static names no data"); }
    char* linked = avra_mangle_symbol(name);
    LLVMSetValueName2(g, linked, strlen(linked));
    LLVMSetLinkage(g, LLVMExternalLinkage);
    free(linked);
}

// The payload address of a headered global already laid out, or of one
// another module lays out (`avra_llvm_static_declared`).
LLVMValueRef avra_llvm_global_payload(LLVMModuleRef m, const char* name) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMValueRef g = LLVMGetNamedGlobal(m, name);
    if (!g) {
        char* linked = avra_mangle_symbol(name);
        g = LLVMGetNamedGlobal(m, linked);
        free(linked);
    }
    if (!g) { avra_trap("compiler defect: a static read names no data"); }
    LLVMValueRef offset = LLVMConstInt(LLVMInt64TypeInContext(ctx), 16, 0);
    return LLVMConstInBoundsGEP2(LLVMInt8TypeInContext(ctx), g, &offset, 1);
}

// A FRAMED BOX's STORAGE: room for a sized box of `n` cells in the fn's own frame, at the top of its entry block, laid
// as runtime/avra_runtime.c's `avra_array_framed` lays it — the header, the AvraArray as the target lays it, the cells,
// their marks — 16-aligned. Its tag is cleared there, so storage no box was laid in reads as holding none.
LLVMValueRef avra_llvm_frame_storage(LLVMBuilderRef b, LLVMModuleRef m, int64_t n) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef i8 = LLVMInt8TypeInContext(ctx);
    LLVMTypeRef i32 = LLVMInt32TypeInContext(ctx);
    LLVMTypeRef i64 = LLVMInt64TypeInContext(ctx);
    LLVMTypeRef ptr = LLVMPointerTypeInContext(ctx, 0);
    LLVMTargetDataRef td = LLVMGetModuleDataLayout(m);
    LLVMTypeRef box_ty = LLVMStructTypeInContext(ctx, (LLVMTypeRef[]){ i64, i64, ptr, ptr, ptr }, 5, 0);
    uint64_t box_bytes = td != NULL ? LLVMABISizeOfType(td, box_ty) : (uint64_t)sizeof(AvraArray);
    uint64_t bytes = (16 + box_bytes + (uint64_t)n * 9 + 15) & ~(uint64_t)15;
    LLVMValueRef fn = LLVMGetBasicBlockParent(LLVMGetInsertBlock(b));
    LLVMBasicBlockRef entry = LLVMGetEntryBasicBlock(fn);
    LLVMValueRef first = LLVMGetFirstInstruction(entry);
    LLVMBuilderRef at = LLVMCreateBuilderInContext(ctx);
    if (first) LLVMPositionBuilderBefore(at, first); else LLVMPositionBuilderAtEnd(at, entry);
    LLVMValueRef mem = LLVMBuildAlloca(at, LLVMArrayType2(i8, bytes), "framed");
    LLVMSetAlignment(mem, 16);
    LLVMBuildStore(at, LLVMConstInt(i32, 0, 0), mem);
    LLVMDisposeBuilder(at);
    return mem;
}

// The runtime's fn `name`, declared on its first use with the type `ty`.
static LLVMValueRef framed_fn(LLVMModuleRef m, const char* name, LLVMTypeRef ty) {
    LLVMValueRef fn = LLVMGetNamedFunction(m, name);
    if (!fn) fn = LLVMAddFunction(m, name, ty);
    return fn;
}

// A framed box made in the storage `mem` of `n` cells: the runtime lays it there and answers its payload.
LLVMValueRef avra_llvm_build_framed(LLVMBuilderRef b, LLVMModuleRef m, LLVMValueRef mem, int64_t n) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef ptr = LLVMPointerTypeInContext(ctx, 0);
    LLVMTypeRef ty = LLVMFunctionType(ptr, (LLVMTypeRef[]){ ptr, LLVMInt64TypeInContext(ctx) }, 2, 0);
    LLVMValueRef args[2] = { mem, LLVMConstInt(LLVMInt64TypeInContext(ctx), (unsigned long long)n, 1) };
    return LLVMBuildCall2(b, ty, framed_fn(m, "avra_array_framed", ty), args, 2, "framed");
}

// The frame's end, told of the framed storage `mem` it holds: the guard's check that no box there outlives it.
void avra_llvm_build_frame_left(LLVMBuilderRef b, LLVMModuleRef m, LLVMValueRef mem) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef ptr = LLVMPointerTypeInContext(ctx, 0);
    LLVMTypeRef ty = LLVMFunctionType(LLVMVoidTypeInContext(ctx), (LLVMTypeRef[]){ ptr }, 1, 0);
    LLVMBuildCall2(b, ty, framed_fn(m, "avra_frame_left", ty), &mem, 1, "");
}

// A `once fn`'s OWN SLOT: one raw pointer word, null-initialized,
// private to this module — UNHEADERED, unlike every other global
// here, because nothing walks it as a box; it holds the ADDRESS
// `OnceRead`/`OnceCommit` load and store through. Idempotent by
// name, so a fn's read and its own commit answer the SAME global.
LLVMValueRef avra_llvm_once_slot(LLVMModuleRef m, const char* name) {
    LLVMValueRef g = LLVMGetNamedGlobal(m, name);
    if (g) { return g; }
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef ptr_ty = LLVMPointerTypeInContext(ctx, 0);
    g = LLVMAddGlobal(m, ptr_ty, name);
    LLVMSetInitializer(g, LLVMConstPointerNull(ptr_ty));
    LLVMSetLinkage(g, LLVMPrivateLinkage);
    return g;
}

// A BYTE THE RUNTIME KEEPS, named: declared here, defined by the
// runtime, so a read is a load of the runtime's own global. Idempotent
// by name.
LLVMValueRef avra_llvm_runtime_byte(LLVMModuleRef m, const char* name) {
    LLVMValueRef g = LLVMGetNamedGlobal(m, name);
    if (g) { return g; }
    g = LLVMAddGlobal(m, LLVMInt8TypeInContext(LLVMGetModuleContext(m)), name);
    LLVMSetLinkage(g, LLVMExternalLinkage);
    return g;
}

// ── Calls ──

LLVMValueRef avra_llvm_build_call(LLVMBuilderRef b, LLVMTypeRef fn_type, LLVMValueRef fn_val, LLVMValueRef* args, int count, const char* name) {
    if (!fn_type) {
        fprintf(stderr, "[CRASH] avra_llvm_build_call: fn_type is NULL (name=%s)\n", name ? name : "(null)");
        abort();
    }
    LLVMTypeRef ret_type = LLVMGetReturnType(fn_type);
    int is_void = (LLVMGetTypeKind(ret_type) == LLVMVoidTypeKind);
    const char* call_name = is_void ? "" : (name ? name : "");
    LLVMValueRef result = LLVMBuildCall2(b, fn_type, fn_val, args, (unsigned)count, call_name);
    if (is_void) {
        LLVMContextRef ctx = LLVMGetModuleContext(LLVMGetGlobalParent(fn_val));
        return LLVMConstInt(LLVMInt64TypeInContext(ctx), 0, 0);
    }
    return result;
}

// A CALL THAT MAY UNWIND: the normal path continues in a block of its own,
// the unwind path lands on `landing`. The builder stands in the continuation.
LLVMValueRef avra_llvm_build_invoke(LLVMBuilderRef b, LLVMTypeRef fn_type, LLVMValueRef fn_val, LLVMValueRef* args, int count, LLVMBasicBlockRef landing) {
    LLVMValueRef fn = LLVMGetBasicBlockParent(LLVMGetInsertBlock(b));
    LLVMContextRef ctx = LLVMGetModuleContext(LLVMGetGlobalParent(fn));
    LLVMBasicBlockRef cont = LLVMAppendBasicBlockInContext(ctx, fn, "cont");
    int is_void = LLVMGetTypeKind(LLVMGetReturnType(fn_type)) == LLVMVoidTypeKind;
    LLVMValueRef result = LLVMBuildInvoke2(b, fn_type, fn_val, args, (unsigned)count, cont, landing, "");
    LLVMPositionBuilderAtEnd(b, cont);
    if (is_void) { return LLVMConstInt(LLVMInt64TypeInContext(ctx), 0, 0); }
    return result;
}

static LLVMTypeRef unwind_type(LLVMContextRef ctx) {
    LLVMTypeRef parts[2] = { LLVMPointerTypeInContext(ctx, 0), LLVMInt32TypeInContext(ctx) };
    return LLVMStructTypeInContext(ctx, parts, 2, 0);
}

static LLVMValueRef personality_of(LLVMModuleRef m) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMValueRef personality = LLVMGetNamedFunction(m, "__gcc_personality_v0");
    if (!personality) {
        personality = LLVMAddFunction(m, "__gcc_personality_v0", LLVMFunctionType(LLVMInt32TypeInContext(ctx), NULL, 0, 1));
    }
    return personality;
}

// The slot a fn keeps its in-flight unwind in, at the start of its entry block:
// the cleanup regions chain by branches, so the value `resume` hands on lives in
// memory, not in a register that only one landing dominates.
LLVMValueRef avra_llvm_unwind_slot(LLVMModuleRef m, LLVMBuilderRef b) {
    LLVMBasicBlockRef here = LLVMGetInsertBlock(b);
    LLVMBasicBlockRef entry = LLVMGetEntryBasicBlock(LLVMGetBasicBlockParent(here));
    LLVMValueRef first = LLVMGetFirstInstruction(entry);
    if (first) { LLVMPositionBuilderBefore(b, first); } else { LLVMPositionBuilderAtEnd(b, entry); }
    LLVMValueRef slot = LLVMBuildAlloca(b, unwind_type(LLVMGetModuleContext(m)), "unwinding");
    LLVMPositionBuilderAtEnd(b, here);
    return slot;
}

// THE UNWIND LANDING: a cleanup-only pad in the current fn, whose personality is
// the C one (cleanups, no catches), named by the fn the first time it has one.
// The pad's value is kept in `slot`.
void avra_llvm_build_landing(LLVMModuleRef m, LLVMBuilderRef b, LLVMValueRef slot) {
    LLVMValueRef fn = LLVMGetBasicBlockParent(LLVMGetInsertBlock(b));
    LLVMSetPersonalityFn(fn, personality_of(m));
    LLVMValueRef pad = LLVMBuildLandingPad(b, unwind_type(LLVMGetModuleContext(m)), personality_of(m), 0, "unwound");
    LLVMSetCleanup(pad, 1);
    LLVMBuildStore(b, pad, slot);
}

// The unwind goes on: what the landing kept is handed to the caller's unwinder.
void avra_llvm_build_resume_slot(LLVMBuilderRef b, LLVMValueRef slot) {
    LLVMContextRef ctx = LLVMGetModuleContext(LLVMGetGlobalParent(LLVMGetBasicBlockParent(LLVMGetInsertBlock(b))));
    LLVMBuildResume(b, LLVMBuildLoad2(b, unwind_type(ctx), slot, "pending"));
}

// ── Control flow ──

LLVMValueRef avra_llvm_build_br(LLVMBuilderRef b, LLVMBasicBlockRef bb) {
    return LLVMBuildBr(b, bb);
}

LLVMValueRef avra_llvm_build_cond_br(LLVMBuilderRef b, LLVMValueRef cond, LLVMBasicBlockRef then_bb, LLVMBasicBlockRef else_bb) {
    return LLVMBuildCondBr(b, cond, then_bb, else_bb);
}

// An N-way branch on an integer selector: the jump table. Cases are
// added one at a time; `default_bb` takes every unlisted value, which
// for a total match is simply the last arm.
LLVMValueRef avra_llvm_build_switch(LLVMBuilderRef b, LLVMValueRef selector,
                                    LLVMBasicBlockRef default_bb, int case_count) {
    return LLVMBuildSwitch(b, selector, default_bb, (unsigned)case_count);
}

void avra_llvm_add_case(LLVMValueRef switch_val, LLVMValueRef on_val, LLVMBasicBlockRef dest) {
    LLVMAddCase(switch_val, on_val, dest);
}

LLVMValueRef avra_llvm_build_unreachable(LLVMBuilderRef b) {
    return LLVMBuildUnreachable(b);
}

LLVMValueRef avra_llvm_build_ret(LLVMBuilderRef b, LLVMValueRef val) {
    return LLVMBuildRet(b, val);
}

LLVMValueRef avra_llvm_build_ret_void(LLVMBuilderRef b) {
    return LLVMBuildRetVoid(b);
}

// ── PHI nodes ──

LLVMValueRef avra_llvm_build_phi(LLVMBuilderRef b, LLVMTypeRef ty, const char* name) {
    if (!ty) {
        fprintf(stderr, "[CRASH] avra_llvm_build_phi: ty is NULL (name=%s)\n", name);
        abort();
    }
    return LLVMBuildPhi(b, ty, name);
}

void avra_llvm_add_incoming(LLVMValueRef phi, LLVMValueRef value, LLVMBasicBlockRef block) {
    LLVMValueRef vals[1] = { value };
    LLVMBasicBlockRef blocks[1] = { block };
    LLVMAddIncoming(phi, vals, blocks, 1);
}

// ── Module output ──

// pdme.7: emit ATOMICALLY (print to a pid-scoped temp, then rename).
// LLVMPrintModuleToFile truncates the destination in place and streams
// the IR out over milliseconds; a concurrent reader of the same .ll —
// exactly the shard/pre-build contention shape, where several bs2
// processes compile one entry — caught it at 0/partial bytes (found by
// --cache-fuzz-parallel). rename() gives readers whole-old or
// whole-new, never mid-stream.
int64_t avra_llvm_print_module_to_file(LLVMModuleRef m, const char* path) {
    char tmp[4096];
    if (snprintf(tmp, sizeof(tmp), "%s.tmp.%d", path, (int)getpid())
            >= (int)sizeof(tmp)) {
        return 1;
    }
    char* error = NULL;
    int result = LLVMPrintModuleToFile(m, tmp, &error);
    if (error) {
        fprintf(stderr, "LLVM error: %s\n", error);
        LLVMDisposeMessage(error);
    }
    if (result != 0) {
        remove(tmp);
        return result;
    }
    if (rename(tmp, path) != 0) {
        remove(tmp);
        return 1;
    }
    return 0;
}

// ONE LINE, ONE WRITE: objects are emitted side by side, and stderr's formatting may write a line in
// pieces, which another emitter's words then split — so each line is formatted whole, then written
// once (whole, as a pipe takes any write under PIPE_BUF), cut to fit with its newline kept.
static void said_line(const char* fmt, ...) {
    char said[1024];
    va_list args;
    va_start(args, fmt);
    int len = vsnprintf(said, sizeof said, fmt, args);
    va_end(args);
    if (len <= 0) return;
    size_t whole = (size_t)len < sizeof said ? (size_t)len : sizeof said - 1;
    said[whole - 1] = '\n';
    ssize_t wrote = write(2, said, whole);
    (void)wrote;
}

// A FILE WRITTEN WHOLE, OR WHY NOT IN WORDS: `bytes` written to `tmp` and
// flushed; a disk that fills mid-write is named — the file it was writing,
// how many of its bytes did not reach it, and what the disk had free —
// never left to the stream's own fatal error, which says no path at all.
static int file_put(const char* tmp, const char* path, const char* bytes, size_t n) {
    int fd = open(tmp, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
    if (fd < 0) {
        said_line("avra: %s couldn't be written — %s\n", path, strerror(errno));
        return 1;
    }
    size_t done = 0;
    int err = 0;
    while (done < n) {
        ssize_t w = write(fd, bytes + done, n - done);
        if (w < 0) {
            if (errno == EINTR) continue;
            err = errno;
            break;
        }
        done += (size_t)w;
    }
    if (!err && fsync(fd) != 0 && errno != EINVAL) err = errno;
    if (close(fd) != 0 && !err) err = errno;
    if (!err) return 0;
    if (err == ENOSPC || err == EDQUOT) {
        struct statvfs fs;
        long long left = statvfs(tmp, &fs) == 0 ? (long long)fs.f_bavail * (long long)fs.f_frsize : -1;
        said_line("avra: the disk is full: %s needed %zu bytes and %zu of them could not be written (%lld bytes free there)\n",
            path, n, n - done, left);
    } else {
        said_line("avra: %s couldn't be written — %s\n", path, strerror(err));
    }
    remove(tmp);
    return 1;
}

// THE SAME MODULE, AS BITCODE: what clang parses far faster than text, and what the
// build path hands it. Atomic the same way — a temp, then rename.
int64_t avra_llvm_write_bitcode_to_file(LLVMModuleRef m, const char* path) {
    char tmp[4096];
    if (snprintf(tmp, sizeof(tmp), "%s.tmp.%d", path, (int)getpid())
            >= (int)sizeof(tmp)) {
        return 1;
    }
    LLVMMemoryBufferRef held = LLVMWriteBitcodeToMemoryBuffer(m);
    int bad = file_put(tmp, path, LLVMGetBufferStart(held), LLVMGetBufferSize(held));
    LLVMDisposeMemoryBuffer(held);
    if (bad) return 1;
    if (rename(tmp, path) != 0) {
        remove(tmp);
        return 1;
    }
    return 0;
}

// A BODY CARRIED TO BE INLINED: its definition stands in its own module, so this copy is dropped once the optimizer
// has read it.
void avra_llvm_set_available_externally(LLVMValueRef f) { LLVMSetLinkage(f, LLVMAvailableExternallyLinkage); }

/* The CPU every machine of a triple has — clang's own default, so an object
   made here is tuned as the C beside it is. Unnamed where clang names none. */
static const char* baseline_cpu(const char* triple) {
    return strncmp(triple, "arm64-apple", 11) == 0 ? "apple-m1" : "";
}

/* The native target, registered once — on the program's own thread, before any
   worker reads the registry. 0 when it stands. */
static int native_target_ready(void) {
    static int ready = 0;
    if (!ready && !(LLVMInitializeNativeTarget() || LLVMInitializeNativeAsmPrinter())) ready = 1;
    return ready ? 0 : 1;
}

/* Whether a triple names WebAssembly. `wasm32` and `wasm64` share the
   spelling's first four characters. */
static int target_is_wasm(const char* triple) {
    return triple != NULL && strncmp(triple, "wasm", 4) == 0;
}

/* The WebAssembly target, registered once, so a module can be built for it
   from a compiler whose OWN target is something else. Guarded by pthread_once:
   every module set-up and every worker may reach it, and unguarded the
   registry could be written twice. */
static pthread_once_t wasm_registry = PTHREAD_ONCE_INIT;
static void wasm_registry_open(void) {
    LLVMInitializeWebAssemblyTargetInfo();
    LLVMInitializeWebAssemblyTarget();
    LLVMInitializeWebAssemblyTargetMC();
    LLVMInitializeWebAssemblyAsmPrinter();
}
static void wasm_target_ready(void) { pthread_once(&wasm_registry, wasm_registry_open); }

/* A target machine per triple, kept for the process — `set_module_target`
   wants one ONLY for its data layout, and building one per module is the same
   layout computed again. They are never disposed: a handful of triples live
   for the run. */
#define AVRA_TARGET_CACHE 8
static struct { char* triple; LLVMTargetMachineRef tm; } g_target_cache[AVRA_TARGET_CACHE];
static int g_target_cache_n = 0;

static LLVMTargetMachineRef target_machine_for(const char* triple) {
    for (int i = 0; i < g_target_cache_n; i++)
        if (strcmp(g_target_cache[i].triple, triple) == 0) return g_target_cache[i].tm;
    if (g_target_cache_n >= AVRA_TARGET_CACHE) return NULL;
    LLVMTargetRef target;
    char* error = NULL;
    if (LLVMGetTargetFromTriple(triple, &target, &error)) {
        if (error) LLVMDisposeMessage(error);
        return NULL;
    }
    LLVMTargetMachineRef tm = LLVMCreateTargetMachine(target, triple, baseline_cpu(triple), "", LLVMCodeGenLevelNone, LLVMRelocPIC, LLVMCodeModelDefault);
    g_target_cache[g_target_cache_n].triple = strdup(triple);
    g_target_cache[g_target_cache_n].tm = tm;
    g_target_cache_n++;
    return tm;
}

/* THE TARGET IS A PROPERTY OF THE MODULE: its triple and data layout decide
   pointer width and every layout below, and they are written into the text a
   reader inspects. Set before anything is emitted, so a body is built for the
   target it will run on. */
void avra_llvm_set_module_target(LLVMModuleRef m, const char* triple) {
    if (!triple || !*triple) return;
    if (target_is_wasm(triple)) wasm_target_ready();
    LLVMSetTarget(m, triple);
    LLVMTargetMachineRef tm = target_machine_for(triple);
    if (tm == NULL) return;
    LLVMTargetDataRef layout = LLVMCreateTargetDataLayout(tm);
    LLVMSetModuleDataLayout(m, layout);
    LLVMDisposeTargetData(layout);
}

// A HOST IMPORT: a declared function with no body, brought in from a named
// wasm module under a named symbol. The browser host implements `avra:rt`
// beside WASI's own imports.
void avra_llvm_set_import(LLVMValueRef fn, const char* module, const char* name) {
    LLVMContextRef ctx = LLVMGetModuleContext(LLVMGetGlobalParent(fn));
    LLVMAttributeRef m = LLVMCreateStringAttribute(ctx, "wasm-import-module", 18, module, (unsigned)strlen(module));
    LLVMAttributeRef n = LLVMCreateStringAttribute(ctx, "wasm-import-name", 16, name, (unsigned)strlen(name));
    LLVMAddAttributeAtIndex(fn, LLVMAttributeFunctionIndex, m);
    LLVMAddAttributeAtIndex(fn, LLVMAttributeFunctionIndex, n);
}

// AN EXPORT: the function keeps its mangled LLVM symbol and the wasm module
// exports it under the name the program wrote.
void avra_llvm_set_export(LLVMValueRef fn, const char* name) {
    LLVMContextRef ctx = LLVMGetModuleContext(LLVMGetGlobalParent(fn));
    LLVMAttributeRef e = LLVMCreateStringAttribute(ctx, "wasm-export-name", 16, name, (unsigned)strlen(name));
    LLVMAddAttributeAtIndex(fn, LLVMAttributeFunctionIndex, e);
}

// THE HOT LEAVES, INLINABLE (runtime/avra_hot.h): the bitcode this
// compiler carries is linked into a module before its passes, every
// KEPT definition AVAILABLE EXTERNALLY — the optimizer may inline it and
// emits none, so a call it keeps resolves to the runtime library's own.
// The leaves take the module's target, never the one clang compiled them
// for, so the inliner finds them compatible. AVRA_INLINE_RUNTIME=0 keeps
// them all calls — a leaf's return address then names its caller exactly.
static int hot_off = 0;

__attribute__((constructor))
static void hot_settled(void) {
    const char* v = getenv("AVRA_INLINE_RUNTIME");
    hot_off = v != NULL && strcmp(v, "0") == 0;
}

// Whether this process's objects carry the hot leaves inlined — a mode of
// the codegen, so a key over what the compiler emits folds it in.
int64_t avra_llvm_inlines_runtime(void) {
    return !hot_off && avra_hot_bc_len != 0;
}

// NOT EVERY HOT LEAF PAYS FOR ITS OWN INLINING: `hot_linked` runs once
// per FILE MODULE, so a kept leaf's body is a cost the optimizer and
// codegen pay again in every module it lands in, not once — the bigger,
// branchier or more COMPOSED a leaf's body, the more that multiplies.
// Which leaves are worth that is a per-leaf question, settled by a
// same-input differential census over `check`'s own instruction count,
// one leaf dropped at a time from the full carried set (perf-notes):
// dropping `avra_array_get`/`avra_array_get_owned` alone costs +8.7
// points — this compiler's own body leans on array reads constantly,
// so losing their inlining anywhere is the whole regression. Dropping
// `avra_box_thawed` or the tagged retain/release wrappers costs under
// 0.1 point each — they buy the smaller module every dropped leaf
// buys, and nothing measurable back, so they stay dropped.
static const char* hot_kept[] = {
    "avra_rc_retain", "avra_rc_release", "avra_array_len", "avra_array_get", "avra_array_get_owned", "avra_slot_get",
    "avra_slot_get_owned", "avra_bytes_at", "avra_bytes_len", "avra_cell_unique", "avra_array_push", "avra_array_push_owned",
    "avra_seat_opened", "avra_slot_unique", "avra_slot_put", "avra_array_holds", "avra_stride_holds", "avra_index_within",
};

static int hot_keep(const char* name) {
    for (int k = 0; k < (int)(sizeof hot_kept / sizeof *hot_kept); k++) {
        if (strcmp(name, hot_kept[k]) == 0) return 1;
    }
    return 0;
}

// A HOT-LEAF LINK THAT FAILS SAYS SO, once a process: a module it leaves without the leaves calls each one
// out of line, a cost nothing else would ever name.
static void hot_failed(const char* why) {
    static int said = 0;
    if (said++) return;
    fprintf(stderr, "avra: the runtime's hot leaves were not linked into a module, so it calls them out of line: %s\n", why);
}

// WHAT A LEAF SAYS OF THE MACHINE IT WAS COMPILED FOR, every key of it: the leaf takes its caller's machine
// instead. One left behind makes the inliner read the pair as conflicting targets and refuse every
// call, with nothing said.
static const char* hot_machine_keys[] = { "target-cpu", "target-features", "tune-cpu" };

// Whether the module `m` calls the leaf `name`: it declares a fn of that name and defines none.
static int hot_called(LLVMModuleRef m, const char* name) {
    LLVMValueRef f = LLVMGetNamedFunction(m, name);
    return f != NULL && LLVMIsDeclaration(f);
}

// Whether `m` calls any kept leaf.
static int hot_wanted(LLVMModuleRef m) {
    for (int k = 0; k < (int)(sizeof hot_kept / sizeof *hot_kept); k++) {
        if (hot_called(m, hot_kept[k])) return 1;
    }
    return 0;
}

// The leaves' bodies `m` reaches no way, erased: a kept leaf it does not call, and a leaf's own helper, once nothing
// left calls it — until none is left. Whether a body is left to link.
static int hot_pruned(LLVMModuleRef hot, LLVMModuleRef m) {
    int erased = 1;
    while (erased) {
        erased = 0;
        LLVMValueRef f = LLVMGetFirstFunction(hot);
        while (f) {
            LLVMValueRef next = LLVMGetNextFunction(f);
            if (!LLVMIsDeclaration(f) && LLVMGetFirstUse(f) == NULL && !hot_called(m, LLVMGetValueName(f))) {
                LLVMDeleteFunction(f);
                erased = 1;
            }
            f = next;
        }
    }
    for (LLVMValueRef f = LLVMGetFirstFunction(hot); f; f = LLVMGetNextFunction(f)) {
        if (!LLVMIsDeclaration(f)) return 1;
    }
    return 0;
}

// THE LEAVES A MODULE CALLS, AND NONE IT DOES NOT, are linked into it: each module is optimized whole, so a body it
// never reaches would be a cost paid again in every module. A module that calls none parses nothing.
static void hot_linked(LLVMModuleRef m) {
    if (hot_off || avra_hot_bc_len == 0 || !hot_wanted(m)) return;
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMMemoryBufferRef buf = LLVMCreateMemoryBufferWithMemoryRange((const char*)avra_hot_bc, (size_t)avra_hot_bc_len, "avra_hot", 0);
    LLVMModuleRef hot;
    int bad = LLVMParseBitcodeInContext2(ctx, buf, &hot);
    LLVMDisposeMemoryBuffer(buf);
    if (bad) { hot_failed("their bitcode did not parse"); return; }
    LLVMValueRef f = LLVMGetFirstFunction(hot);
    while (f) {
        LLVMValueRef next = LLVMGetNextFunction(f);
        if (LLVMIsDeclaration(f)) { f = next; continue; }
        // A dropped leaf is ERASED, not left at its own linkage: linking
        // it in as a second External definition of a symbol the caller
        // module already declares would give every module its own copy
        // of the body — worse than before this file existed. A leaf's
        // own internal helper is part of its body, and stays.
        LLVMLinkage linkage = LLVMGetLinkage(f);
        int own = linkage == LLVMInternalLinkage || linkage == LLVMPrivateLinkage;
        if (!own && !hot_keep(LLVMGetValueName(f))) { LLVMDeleteFunction(f); f = next; continue; }
        for (int k = 0; k < (int)(sizeof hot_machine_keys / sizeof *hot_machine_keys); k++) {
            LLVMRemoveStringAttributeAtIndex(f, LLVMAttributeFunctionIndex, hot_machine_keys[k], (unsigned)strlen(hot_machine_keys[k]));
        }
        if (LLVMGetLinkage(f) == LLVMExternalLinkage) LLVMSetLinkage(f, LLVMAvailableExternallyLinkage);
        f = next;
    }
    if (!hot_pruned(hot, m)) {
        LLVMDisposeModule(hot);
        return;
    }
    LLVMSetTarget(hot, LLVMGetTarget(m));
    LLVMSetDataLayout(hot, LLVMGetDataLayoutStr(m));
    if (LLVMLinkModules2(m, hot)) hot_failed("linking their bitcode into the module failed");
}

// WHETHER THE LINKER DROPS UNREACHED CODE BY ATOM (Mach-O, every symbol a
// subsection) or BY SECTION (ELF). The one predicate the link option and
// the emitted sections both read.
int64_t avra_llvm_drops_by_atom(void) {
#ifdef __APPLE__
    return 1;
#else
    return 0;
#endif
}

// Whether a constant's value holds an address — a relocation the loader
// writes, which keeps a datum out of a read-only section.
static int holds_address(LLVMValueRef c) {
    if (LLVMIsAGlobalValue(c) || LLVMIsABlockAddress(c)) return 1;
    int n = LLVMGetNumOperands(c);
    for (int i = 0; i < n; i++) {
        LLVMValueRef op = LLVMGetOperand(c, (unsigned)i);
        if (op && holds_address(op)) return 1;
    }
    return 0;
}

// The section a LOCAL datum stands in, by what the loader does with it:
// written, zeroed, relocated then frozen, or read only. A mergeable
// constant (an unnamed-address one with no address in it) stays where
// the module put it, merged with its equals.
static const char* local_section_kind(LLVMValueRef g) {
    LLVMValueRef init = LLVMGetInitializer(g);
    if (!init || LLVMIsThreadLocal(g)) return NULL;
    if (!LLVMIsGlobalConstant(g)) return LLVMIsNull(init) ? ".bss" : ".data";
    if (holds_address(init)) return ".data.rel.ro";
    return LLVMGetUnnamedAddress(g) == LLVMNoUnnamedAddr ? ".rodata" : NULL;
}

// ELF DROPS BY SECTION, so every definition stands in a section of its
// own and the link's --gc-sections drops the ones nothing reaches — what
// clang's -ffunction-sections -fdata-sections ask of a target, which the
// C API cannot. A named definition takes a group keyed by its own name
// (a comdat), which gets it a section of the right kind and gathers a
// fn's jump tables beside it; the group never deduplicates, so two
// definitions of one name stay a link error. A local one takes a section
// named for its kind and numbered within its module.
static void sectioned(LLVMModuleRef m, LLVMValueRef g, int is_fn, int* nth) {
    const char* held = LLVMGetSection(g);
    if (LLVMIsDeclaration(g) || LLVMGetComdat(g) || (held && *held)) return;
    LLVMLinkage l = LLVMGetLinkage(g);
    if (l == LLVMAvailableExternallyLinkage) return;
    if (l != LLVMInternalLinkage && l != LLVMPrivateLinkage) {
        LLVMComdatRef group = LLVMGetOrInsertComdat(m, LLVMGetValueName(g));
        LLVMSetComdatSelectionKind(group, LLVMNoDeduplicateComdatSelectionKind);
        LLVMSetComdat(g, group);
        return;
    }
    const char* kind = is_fn ? ".text" : local_section_kind(g);
    if (!kind) return;
    char section[48];
    snprintf(section, sizeof(section), "%s.avra.local.%d", kind, (*nth)++);
    LLVMSetSection(g, section);
}

static void sectioned_by_definition(LLVMModuleRef m) {
    if (avra_llvm_drops_by_atom()) return;
    int nth = 0;
    for (LLVMValueRef f = LLVMGetFirstFunction(m); f; f = LLVMGetNextFunction(f)) sectioned(m, f, 1, &nth);
    for (LLVMValueRef g = LLVMGetFirstGlobal(m); g; g = LLVMGetNextGlobal(g)) sectioned(m, g, 0, &nth);
}

// AT LEVEL 0 A LANDING READS BOTH REGISTERS THE UNWINDER HANDS IT. The fast register allocator skips the reload of a
// value it placed in a register its block is entered with (RegAllocFast's `reloadAtBegin`): with either of the two read by
// nothing, a cleanup's own argument there would be what the unwinder left. An empty asm reads them, and is no instruction.
static void landings_read(LLVMModuleRef m) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef taken[2] = {LLVMPointerTypeInContext(ctx, 0), LLVMInt32TypeInContext(ctx)};
    LLVMTypeRef ty = LLVMFunctionType(LLVMVoidTypeInContext(ctx), taken, 2, 0);
    LLVMValueRef read = LLVMGetInlineAsm(ty, "", 0, "r,r", 3, 1, 0, LLVMInlineAsmDialectATT, 0);
    LLVMBuilderRef b = LLVMCreateBuilderInContext(ctx);
    for (LLVMValueRef f = LLVMGetFirstFunction(m); f; f = LLVMGetNextFunction(f))
        for (LLVMBasicBlockRef bb = LLVMGetFirstBasicBlock(f); bb; bb = LLVMGetNextBasicBlock(bb)) {
            LLVMValueRef pad = LLVMGetFirstInstruction(bb);
            if (!pad || !LLVMIsALandingPadInst(pad)) continue;
            LLVMPositionBuilderBefore(b, LLVMGetNextInstruction(pad));
            LLVMValueRef parts[2] = {LLVMBuildExtractValue(b, pad, 0, "unwound"), LLVMBuildExtractValue(b, pad, 1, "chosen")};
            LLVMBuildCall2(b, ty, read, parts, 2, "");
        }
    LLVMDisposeBuilder(b);
}

// A MODULE AS AN OBJECT: the `default<O1>`-style pipeline clang runs on
// bitcode, then the native target's code generator, at clang's level 0..3.
// Atomic as the writers above — a temp, then rename. Answers 0, or 1 with the
// reason on stderr. It touches its module's context and nothing shared, so a
// worker runs it.
// the targeted hand-off, defined below, is declared here for the bridge above it
int64_t avra_llvm_emit_object_later_targeted(LLVMModuleRef m, LLVMContextRef lc, const char* path, int64_t level, int64_t workers, const char* target);

static int object_written(LLVMModuleRef m, const char* path, int64_t level, const char* wanted) {
    char tmp[4096];
    if (snprintf(tmp, sizeof(tmp), "%s.tmp.%d", path, (int)getpid()) >= (int)sizeof(tmp)) return 1;
    // THE CALLER'S TARGET WINS: it is what the module was built for, so the
    // code generator must agree with the layout those bodies were built
    // under. Only a caller that names none falls back to the host's.
    char* default_triple = NULL;
    const char* triple = (wanted && *wanted) ? wanted : LLVMGetTarget(m);
    if (!triple || !*triple) { default_triple = LLVMGetDefaultTargetTriple(); triple = default_triple; }
    if (target_is_wasm(triple)) wasm_target_ready();
    char* error = NULL;
    LLVMTargetRef target;
    if (LLVMGetTargetFromTriple(triple, &target, &error)) {
        fprintf(stderr, "avra: no target for %s — %s\n", triple, error ? error : "");
        if (error) LLVMDisposeMessage(error);
        if (default_triple) LLVMDisposeMessage(default_triple);
        return 1;
    }
    LLVMCodeGenOptLevel cg = level < 0 ? LLVMCodeGenLevelDefault : level == 0 ? LLVMCodeGenLevelNone
                           : level == 1 ? LLVMCodeGenLevelLess
                           : level == 2 ? LLVMCodeGenLevelDefault : LLVMCodeGenLevelAggressive;
    LLVMTargetMachineRef tm = LLVMCreateTargetMachine(target, triple, baseline_cpu(triple), "", cg, LLVMRelocPIC, LLVMCodeModelDefault);
    LLVMSetTarget(m, triple);
    sites_placed(m, triple);
    LLVMTargetDataRef layout = LLVMCreateTargetDataLayout(tm);
    LLVMSetModuleDataLayout(m, layout);
    int failed = 0;
    int off_host = target_is_wasm(triple);
    if (level > 0) {
        // THE HOT LEAVES' BITCODE IS THE HOST'S, so it is linked into a
        // host-targeted module alone: its 64-bit pointer layout would
        // contradict a wasm32 module's. A wasm build takes the leaves as
        // ordinary calls into the runtime library instead.
        if (!off_host) hot_linked(m);
        char passes[32];
        if (level < 0) snprintf(passes, sizeof(passes), "default<Oz>");
        else snprintf(passes, sizeof(passes), "default<O%d>", level > 3 ? 3 : (int)level);
        LLVMPassBuilderOptionsRef opts = LLVMCreatePassBuilderOptions();
        // Structural duplicates (a pointer-shaped generic's instantiations)
        // fold into thunks. Sound while no fn is `unnamed_addr`: the pass
        // then merges bodies, never addresses. OFF-HOST it stays off: the
        // pass marks its merges with a COMDAT, and WebAssembly accepts only
        // SelectionKind::Any — lowering refuses the module outright.
        if (!off_host) LLVMPassBuilderOptionsSetMergeFunctions(opts, 1);
        // Equal exit tails merge before the pipeline hoists them: an unwinding
        // call (`invoke`) keeps each tail apart until its callee is known
        // nounwind, and the default order hoists first.
        double t0 = emit_timed() ? clock_seconds(CLOCK_THREAD_CPUTIME_ID) : 0;
        LLVMErrorRef ran = LLVMRunPasses(m, "cgscc(function-attrs),function(simplifycfg<sink-common-insts>)", tm, opts);
        if (!ran) ran = LLVMRunPasses(m, passes, tm, opts);
        if (emit_timed()) { double t = clock_seconds(CLOCK_THREAD_CPUTIME_ID) - t0; pthread_mutex_lock(&emit_mu); emit_clock.passes += t; pthread_mutex_unlock(&emit_mu); }
        LLVMDisposePassBuilderOptions(opts);
        if (ran) {
            char* why = LLVMGetErrorMessage(ran);
            fprintf(stderr, "avra: the optimizer refused — %s\n", why);
            LLVMDisposeErrorMessage(why);
            failed = 1;
        }
    }
    // wasm-ld garbage-collects functions itself; the ELF section discipline
    // is the host linker's and names sections wasm has no use for.
    // AT LEVEL 0 a value stands in no slot it does not need, which halves a
    // frame, and a fn that ends in a call of itself is a loop, as at any level:
    // a program written so runs as deep. A SWITCH IS A TREE OF COMPARES: the
    // fast instruction selector selects no `switch`, and handing each one to the
    // slow selector costs more than the compares do. A CALL THAT MAY UNWIND ENDS ITS BLOCK, AND ARM64'S LEVEL-0 SELECTOR
    // SETS WHAT ARMS MEET WITH BEFORE IT: `break-crit-edges` puts a block after the call, where its answer stands.
    if (level == 0) {
        LLVMPassBuilderOptionsRef opts = LLVMCreatePassBuilderOptions();
        LLVMErrorRef ran = LLVMRunPasses(m, "function(sroa,early-cse,simplifycfg,tailcallelim,lower-switch,break-crit-edges)", tm, opts);
        LLVMDisposePassBuilderOptions(opts);
        if (ran) {
            char* why = LLVMGetErrorMessage(ran);
            fprintf(stderr, "avra: the module could not be made ready — %s\n", why);
            LLVMDisposeErrorMessage(why);
            failed = 1;
        }
        landings_read(m);
    }
    if (!failed && !off_host) sectioned_by_definition(m);
    double g0 = emit_timed() ? clock_seconds(CLOCK_THREAD_CPUTIME_ID) : 0;
    LLVMMemoryBufferRef object = NULL;
    if (!failed && LLVMTargetMachineEmitToMemoryBuffer(tm, m, LLVMObjectFile, &error, &object)) {
        fprintf(stderr, "avra: no object for %s — %s\n", path, error ? error : "");
        if (error) LLVMDisposeMessage(error);
        failed = 1;
    }
    if (object) {
        if (!failed) failed = file_put(tmp, path, LLVMGetBufferStart(object), LLVMGetBufferSize(object));
        LLVMDisposeMemoryBuffer(object);
    }
    if (emit_timed()) {
        double t = clock_seconds(CLOCK_THREAD_CPUTIME_ID) - g0;
        pthread_mutex_lock(&emit_mu);
        emit_clock.codegen += t;
        emit_clock.last = clock_seconds(CLOCK_MONOTONIC);
        pthread_mutex_unlock(&emit_mu);
    }
    LLVMDisposeTargetData(layout);
    LLVMDisposeTargetMachine(tm);
    if (default_triple) LLVMDisposeMessage(default_triple);
    if (failed || rename(tmp, path) != 0) { remove(tmp); return 1; }
    return 0;
}

// ── Objects, made by workers ────────────────────────────────────
// A module is built on the program's one thread and HANDED OVER with its
// context; a worker writes its object and disposes the context, the module
// with it. LLVM is safe a context a thread, and a module here has a context of
// its own. The queue is BOUNDED: a builder that outruns the workers waits, so
// the modules alive are the workers' and a few more.

// A module handed over: counted, and the program thread's CPU since its context opened.
static void module_handed(LLVMModuleRef m) {
    long fns = 0, instrs = 0;
    for (LLVMValueRef f = LLVMGetFirstFunction(m); f; f = LLVMGetNextFunction(f)) {
        if (LLVMIsDeclaration(f)) continue;
        fns++;
        for (LLVMBasicBlockRef bb = LLVMGetFirstBasicBlock(f); bb; bb = LLVMGetNextBasicBlock(bb))
            for (LLVMValueRef i = LLVMGetFirstInstruction(bb); i; i = LLVMGetNextInstruction(i)) instrs++;
    }
    double now = clock_seconds(CLOCK_THREAD_CPUTIME_ID);
    pthread_mutex_lock(&emit_mu);
    if (emit_clock.modules == 0) emit_clock.first = clock_seconds(CLOCK_MONOTONIC);
    emit_clock.modules++;
    emit_clock.fns += fns;
    emit_clock.instrs += instrs;
    if (module_opened >= 0) emit_clock.built += now - module_opened;
    pthread_mutex_unlock(&emit_mu);
    module_opened = -1;
}

typedef struct EmitJob { LLVMModuleRef m; LLVMContextRef lc; char* path; int64_t level; char* target; struct EmitJob* next; } EmitJob;

static pthread_mutex_t emit_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t emit_work = PTHREAD_COND_INITIALIZER;
static pthread_cond_t emit_room = PTHREAD_COND_INITIALIZER;
static pthread_cond_t emit_idle = PTHREAD_COND_INITIALIZER;
static EmitJob* emit_head = NULL;
static EmitJob* emit_tail = NULL;
static int emit_queued = 0, emit_active = 0, emit_workers = 0, emit_failed = 0;

// A pass recurses as deep as a function's dominator tree, so a worker's stack is a
// compiler's, never the platform's small default for a second thread: reserved,
// and paged in only as deep as a pass reaches.
static const size_t EMIT_STACK = (size_t)64 << 20;

static void* emit_worker(void* unused) {
    (void)unused;
    for (;;) {
        pthread_mutex_lock(&emit_mu);
        while (!emit_head) pthread_cond_wait(&emit_work, &emit_mu);
        EmitJob* j = emit_head;
        emit_head = j->next;
        if (!emit_head) emit_tail = NULL;
        emit_queued--;
        emit_active++;
        pthread_cond_signal(&emit_room);
        pthread_mutex_unlock(&emit_mu);
        int bad = object_written(j->m, j->path, j->level, j->target);
        LLVMContextDispose(j->lc);
        free(j->path);
        free(j->target);
        free(j);
        pthread_mutex_lock(&emit_mu);
        emit_active--;
        emit_failed += bad;
        if (!emit_head && !emit_active) pthread_cond_broadcast(&emit_idle);
        pthread_mutex_unlock(&emit_mu);
    }
    return NULL;
}

// A FORKED PROCESS HAS NO WORKERS: the threads stay behind in the parent, so the child's queue
// starts empty and its first hand-off starts its own. The lock is held across the fork, so neither
// side sees the queue half-changed.
static void emit_fork_prepared(void) { pthread_mutex_lock(&emit_mu); }
static void emit_fork_parent(void) { pthread_mutex_unlock(&emit_mu); }
static void emit_fork_child(void) {
    emit_head = emit_tail = NULL;
    emit_queued = emit_active = emit_workers = emit_failed = 0;
    pthread_mutex_init(&emit_mu, NULL);
    pthread_cond_init(&emit_work, NULL);
    pthread_cond_init(&emit_room, NULL);
    pthread_cond_init(&emit_idle, NULL);
}

__attribute__((constructor))
static void emit_fork_ready(void) { pthread_atfork(emit_fork_prepared, emit_fork_parent, emit_fork_child); }

// THE MODULE AND ITS CONTEXT ARE THE WORKERS' FROM HERE: the caller touches
// neither again. `workers` is how many may run at once, heard the first time.
// Answers 0, or 1 when the module could not be handed over — it is disposed
// all the same. `target` names the triple this module was built for, and
// overrides the module's own only when it names none.
// THE BRIDGE: the committed seed predates the target argument and calls this
// five-argument spelling. Changing the symbol's arity would make the seed's
// call read a sixth argument that is not there; the target rides a NEW symbol
// and the old one delegates, so the seed keeps linking while the source moves.
int64_t avra_llvm_emit_object_later(LLVMModuleRef m, LLVMContextRef lc, const char* path, int64_t level, int64_t workers) {
    return avra_llvm_emit_object_later_targeted(m, lc, path, level, workers, NULL);
}

int64_t avra_llvm_emit_object_later_targeted(LLVMModuleRef m, LLVMContextRef lc, const char* path, int64_t level, int64_t workers, const char* target) {
    // the module carries its target already; the argument lets a caller name
    // one for a module that does not, and never overrides what is set
    if (target && *target && (!LLVMGetTarget(m) || !*LLVMGetTarget(m))) avra_llvm_set_module_target(m, target);
    EmitJob* j = native_target_ready() ? NULL : (EmitJob*)malloc(sizeof(EmitJob));
    char* kept = j ? strdup(path) : NULL;
    char* held = (j && target && *target) ? strdup(target) : NULL;
    if (!kept || (target && *target && !held)) { free(kept); free(held); free(j); LLVMContextDispose(lc); return 1; }
    *j = (EmitJob){ m, lc, kept, level, held, NULL };
    if (emit_timed()) module_handed(m);
    double w0 = emit_timed() ? clock_seconds(CLOCK_MONOTONIC) : 0;
    pthread_mutex_lock(&emit_mu);
    while (emit_workers < workers) {
        pthread_t t;
        pthread_attr_t attr;
        pthread_attr_init(&attr);
        pthread_attr_setstacksize(&attr, EMIT_STACK);
        int failed = pthread_create(&t, &attr, emit_worker, NULL);
        pthread_attr_destroy(&attr);
        if (failed != 0) break;
        pthread_detach(t);
        emit_workers++;
    }
    if (emit_workers == 0) {
        pthread_mutex_unlock(&emit_mu);
        int bad = object_written(m, kept, level, target);
        LLVMContextDispose(lc);
        free(kept);
        free(held);
        free(j);
        return bad;
    }
    while (emit_queued >= 2 * emit_workers) pthread_cond_wait(&emit_room, &emit_mu);
    if (emit_timed()) emit_clock.waited += clock_seconds(CLOCK_MONOTONIC) - w0;
    if (emit_tail) emit_tail->next = j; else emit_head = j;
    emit_tail = j;
    emit_queued++;
    pthread_cond_signal(&emit_work);
    pthread_mutex_unlock(&emit_mu);
    return 0;
}

// EVERY MODULE HANDED OVER, WRITTEN: waits for the workers, and answers how
// many objects were NOT written — counted once, so the next build starts at none.
int64_t avra_llvm_objects_unwritten(void) {
    pthread_mutex_lock(&emit_mu);
    while (emit_head || emit_active) pthread_cond_wait(&emit_idle, &emit_mu);
    int64_t failed = emit_failed;
    emit_failed = 0;
    if (emit_timed() && emit_clock.modules > 0) {
        fprintf(stderr, "emit: %d module(s), %ld fn(s), %ld instruction(s); built %.2fs CPU, waited for a worker %.2fs; workers: passes %.2fs CPU, codegen %.2fs CPU; first hand-off to last object %.2fs\n",
            emit_clock.modules, emit_clock.fns, emit_clock.instrs, emit_clock.built, emit_clock.waited, emit_clock.passes, emit_clock.codegen, emit_clock.last - emit_clock.first);
        emit_clock = (EmitClock){ 1, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
    }
    pthread_mutex_unlock(&emit_mu);
    return failed;
}

int64_t avra_llvm_verify_module_print(LLVMModuleRef m) {
    char* error = NULL;
    int result = LLVMVerifyModule(m, LLVMPrintMessageAction, &error);
    if (error) LLVMDisposeMessage(error);
    return result;
}

// Verify a single function. Returns 0 if valid, 1 if invalid.
// Prints the error to stderr with the function name for easy debugging.
int64_t avra_llvm_verify_function(LLVMValueRef fn_val) {
    int result = LLVMVerifyFunction(fn_val, LLVMPrintMessageAction);
    if (result) {
        const char* name = LLVMGetValueName(fn_val);
        fprintf(stderr, "FATAL: LLVM verification failed for function `%s`\n", name ? name : "<unknown>");
    }
    return result;
}

// ── Type introspection ──

// Cast a value to match an expected type. Handles all combinations:
//   ptr ↔ integer: ptrtoint / inttoptr
//   integer ↔ integer (different widths): zext / trunc
//   double ↔ i64: bitcast (bit reinterpretation)
//   smaller int → double: sitofp
//   double → smaller int: fptosi
// Returns val unchanged if types already match.
LLVMValueRef avra_llvm_cast_to_type(LLVMBuilderRef b, LLVMValueRef val, LLVMTypeRef expected) {
    LLVMTypeRef actual = LLVMTypeOf(val);
    if (actual == expected) return val;
    LLVMTypeKind ak = LLVMGetTypeKind(actual);
    LLVMTypeKind ek = LLVMGetTypeKind(expected);

    // ptr → integer
    if (ak == LLVMPointerTypeKind && ek == LLVMIntegerTypeKind)
        return LLVMBuildPtrToInt(b, val, expected, "cast");
    // integer → ptr
    if (ak == LLVMIntegerTypeKind && ek == LLVMPointerTypeKind)
        return LLVMBuildIntToPtr(b, val, expected, "cast");
    // integer → integer. NARROWING is sign-agnostic and safe here.
    // WIDENING is not: only the CALLER knows whether the value is
    // signed, and a helper named "cast to type" must not guess — an
    // unconditional zero-extend is the C-int defect written in C.
    // The one caller that widens says so at its site.
    if (ak == LLVMIntegerTypeKind && ek == LLVMIntegerTypeKind) {
        unsigned aw = LLVMGetIntTypeWidth(actual);
        unsigned ew = LLVMGetIntTypeWidth(expected);
        if (aw > ew) return LLVMBuildTrunc(b, val, expected, "cast");
        if (aw < ew) avra_trap("cast_to_type asked to WIDEN an integer — the sign is the caller's to name: build_zext or build_sext");
        return val;
    }
    // A REINTERPRETATION, never a conversion, settled by R15a: a value
    // enum's word slot is an i64 whichever payload it carries, so a
    // float payload crossing it is the same 64 bits under a different
    // type. i64 -> double is real and exercised — `Ins.Extract`'s
    // destination cast (llvm_emit.av) reads a value enum's Float
    // payload back this way, and the slot it reads from is always i64,
    // so this always bitcasts. double -> i64 is not reached by
    // anything today: the one caller that packs a float INTO the word
    // slot (`pack_value`'s `valued` branch) goes through `worded`,
    // which bitcasts directly rather than asking this general
    // function. Both narrower-width arms (FPToSI/SIToFP) stay a real
    // NUMERIC conversion, for a narrower float value nothing asks for
    // yet.
    // double ↔ i64: bitcast (preserves bits)
    if (ak == LLVMDoubleTypeKind && ek == LLVMIntegerTypeKind) {
        unsigned ew = LLVMGetIntTypeWidth(expected);
        if (ew == 64) return LLVMBuildBitCast(b, val, expected, "cast");
        return LLVMBuildFPToSI(b, val, expected, "cast");
    }
    if (ak == LLVMIntegerTypeKind && ek == LLVMDoubleTypeKind) {
        unsigned aw = LLVMGetIntTypeWidth(actual);
        if (aw == 64) return LLVMBuildBitCast(b, val, expected, "cast");
        return LLVMBuildSIToFP(b, val, expected, "cast");
    }
    // ptr ↔ double: chain through i64
    if (ak == LLVMPointerTypeKind && ek == LLVMDoubleTypeKind) {
        LLVMContextRef ctx = LLVMGetTypeContext(expected);
        LLVMValueRef i = LLVMBuildPtrToInt(b, val, LLVMInt64TypeInContext(ctx), "cast");
        return LLVMBuildBitCast(b, i, expected, "cast");
    }
    if (ak == LLVMDoubleTypeKind && ek == LLVMPointerTypeKind) {
        LLVMContextRef ctx = LLVMGetTypeContext(actual);
        LLVMValueRef i = LLVMBuildBitCast(b, val, LLVMInt64TypeInContext(ctx), "cast");
        return LLVMBuildIntToPtr(b, i, expected, "cast");
    }
    return val;
}

// ── What a link's output needs of its disk ──
// The bytes free to this process on the file system holding `path`, or -1 where it can't be asked.
int64_t avra_disk_free_bytes(const char* path) {
    struct statvfs v;
    if (statvfs(path, &v) != 0) return -1;
    return (int64_t)v.f_bavail * (int64_t)v.f_frsize;
}

// The size of the file at `path`, or 0 where none stands.
int64_t avra_file_bytes(const char* path) {
    struct stat st;
    return stat(path, &st) == 0 ? (int64_t)st.st_size : 0;
}

// THE FILE `from` PLACED AT `to` WITHOUT A BYTE WRITTEN: linked beside `to`, then renamed onto it, so
// `to` is the old file or the new and never half of one. 0, or -errno where the two stand on file
// systems a link can't join (the caller copies then). The link beside `to` never outlives the call:
// a rename onto a link of the same file succeeds and moves nothing (POSIX), so it is unlinked after.
int64_t avra_file_placed(const char* from, const char* to) {
    char tmp[4096];
    if (snprintf(tmp, sizeof(tmp), "%s.placing.%d", to, (int)getpid()) >= (int)sizeof(tmp)) return -ENAMETOOLONG;
    unlink(tmp);
    if (link(from, tmp) != 0) return -errno;
    if (rename(tmp, to) != 0) { int e = errno; unlink(tmp); return -e; }
    unlink(tmp);
    return 0;
}

// THE PROGRAM'S CLOSER TABLE, the runtime's `avra_program_closers` and its
// count: one entry per closer in `closers`, each a declared fn of one seat.
// An entry names its closer and calls it through a thunk of the table's one
// shape, `void (void* ctx, int64_t raw)`, which hands the raw word to the
// closer as its seat's own type — a pointer, or a word narrowed to its
// width — and drops what the closer answers.
void avra_llvm_closer_table(LLVMModuleRef m, LLVMValueRef* closers, int32_t n) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef ptr_ty = LLVMPointerTypeInContext(ctx, 0);
    LLVMTypeRef word = LLVMInt64TypeInContext(ctx);
    LLVMTypeRef seats[2] = { ptr_ty, word };
    LLVMTypeRef thunk_ty = LLVMFunctionType(LLVMVoidTypeInContext(ctx), seats, 2, 0);
    LLVMTypeRef parts[3] = { ptr_ty, ptr_ty, ptr_ty };
    LLVMTypeRef entry_ty = LLVMStructTypeInContext(ctx, parts, 3, 0);
    LLVMValueRef* entries = (LLVMValueRef*)calloc((size_t)(n > 0 ? n : 1), sizeof(LLVMValueRef));
    LLVMBuilderRef b = LLVMCreateBuilderInContext(ctx);
    for (int32_t i = 0; i < n; i++) {
        LLVMValueRef closer = closers[i];
        size_t len = 0;
        const char* name = LLVMGetValueName2(closer, &len);
        LLVMTypeRef closer_ty = LLVMGlobalGetValueType(closer);
        if (LLVMCountParamTypes(closer_ty) != 1) avra_trap("compiler defect: a resource closer takes one seat");
        LLVMTypeRef seat;
        LLVMGetParamTypes(closer_ty, &seat);
        char* thunk_name = (char*)malloc(len + 13);
        snprintf(thunk_name, len + 13, "avra_closer_%s", name);
        LLVMValueRef thunk = avra_llvm_add_function(m, thunk_name, thunk_ty);
        free(thunk_name);
        LLVMSetLinkage(thunk, LLVMInternalLinkage);
        LLVMPositionBuilderAtEnd(b, LLVMAppendBasicBlockInContext(ctx, thunk, "entry"));
        LLVMValueRef raw = LLVMGetParam(thunk, 1);
        LLVMValueRef arg = raw;
        if (LLVMGetTypeKind(seat) == LLVMPointerTypeKind) {
            arg = LLVMBuildIntToPtr(b, raw, seat, "");
        } else if (LLVMGetTypeKind(seat) == LLVMIntegerTypeKind && LLVMGetIntTypeWidth(seat) < 64) {
            arg = LLVMBuildTrunc(b, raw, seat, "");
        } else if (seat != word) {
            avra_trap("compiler defect: a resource closer's seat is neither a pointer nor a word");
        }
        LLVMBuildCall2(b, closer_ty, closer, &arg, 1, "");
        LLVMBuildRetVoid(b);
        LLVMValueRef text = LLVMConstStringInContext(ctx, name, (unsigned)len, 0);
        LLVMValueRef named = LLVMAddGlobal(m, LLVMTypeOf(text), "");
        LLVMSetInitializer(named, text);
        LLVMSetGlobalConstant(named, 1);
        LLVMSetLinkage(named, LLVMPrivateLinkage);
        LLVMSetUnnamedAddress(named, LLVMGlobalUnnamedAddr);
        LLVMValueRef fields[3] = { named, thunk, LLVMConstPointerNull(ptr_ty) };
        entries[i] = LLVMConstStructInContext(ctx, fields, 3, 0);
    }
    LLVMDisposeBuilder(b);
    LLVMValueRef table = LLVMConstArray2(entry_ty, entries, (uint64_t)n);
    LLVMValueRef g = LLVMAddGlobal(m, LLVMTypeOf(table), "avra_program_closers");
    LLVMSetInitializer(g, table);
    LLVMSetGlobalConstant(g, 1);
    free(entries);
    LLVMValueRef count = LLVMAddGlobal(m, word, "avra_program_closer_count");
    LLVMSetInitializer(count, LLVMConstInt(word, (unsigned long long)n, 0));
    LLVMSetGlobalConstant(count, 1);
}

// The prefix of the LLVM this compiler was built against, empty where its build named none.
#ifndef AVRA_LLVM_PREFIX
#define AVRA_LLVM_PREFIX ""
#endif

const char* avra_llvm_prefix_at(void) { return AVRA_LLVM_PREFIX; }

int64_t avra_llvm_prefix_length(void) { return (int64_t)strlen(AVRA_LLVM_PREFIX); }

// A BODY THAT NOTES IT RAN: its first act hands the runtime its unit's id cell, a private word of this module, zero
// until the runtime names the unit by `name` once (avra_units.c), and the name. The call is to a hot leaf.
void avra_llvm_unit_note(LLVMBuilderRef b, LLVMModuleRef m, const char* name) {
    LLVMContextRef ctx = LLVMGetModuleContext(m);
    LLVMTypeRef i32 = LLVMInt32TypeInContext(ctx);
    LLVMTypeRef ptr = LLVMPointerTypeInContext(ctx, 0);
    LLVMValueRef cell = LLVMAddGlobal(m, i32, "");
    LLVMSetInitializer(cell, LLVMConstInt(i32, 0, 0));
    LLVMSetLinkage(cell, LLVMPrivateLinkage);
    LLVMValueRef text = LLVMConstStringInContext2(ctx, name, strlen(name), 0);
    LLVMValueRef held = LLVMAddGlobal(m, LLVMTypeOf(text), "");
    LLVMSetInitializer(held, text);
    LLVMSetGlobalConstant(held, 1);
    LLVMSetLinkage(held, LLVMPrivateLinkage);
    LLVMSetUnnamedAddress(held, LLVMGlobalUnnamedAddr);
    LLVMTypeRef params[2] = { ptr, ptr };
    LLVMTypeRef fty = LLVMFunctionType(LLVMVoidTypeInContext(ctx), params, 2, 0);
    LLVMValueRef f = LLVMGetNamedFunction(m, "avra_unit_ran");
    if (!f) f = LLVMAddFunction(m, "avra_unit_ran", fty);
    LLVMValueRef args[2] = { cell, held };
    LLVMBuildCall2(b, fty, f, args, 2, "");
}

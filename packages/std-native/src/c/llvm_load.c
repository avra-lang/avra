// LLVM, LOADED BY THE FIRST CALL INTO IT: this package links no LLVM, so a build that emits nothing never pays its loading,
// and what it loads is the prefix's own library, as its makers optimized it.
#include <dlfcn.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <llvm-c/Core.h>
#include <llvm/Config/llvm-config.h>

// A compiler that carries LLVM calls it by LLVM's own names: nothing here stands between.
#ifndef AVRA_LLVM_INSIDE

#ifndef AVRA_LLVM_PREFIX
#define AVRA_LLVM_PREFIX ""
#endif

// Every fn of LLVM's the package calls, on any platform. The machine's own target goes by the names LLVM gives it,
// so each way of naming one lets it be read first. One missing here is a name the link finds nowhere; `held_by`
// refuses one LLVM does not hold.
#define LLVM_CALLED(X) \
    X(LLVMABISizeOfType) X(LLVMAddAlias2) X(LLVMAddAttributeAtIndex) X(LLVMAddCase) X(LLVMAddFunction) X(LLVMAddGlobal) X(LLVMAddIncoming) \
    X(LLVMAppendBasicBlockInContext) X(LLVMArrayType2) X(LLVMBuildAdd) X(LLVMBuildAlloca) X(LLVMBuildAnd) X(LLVMBuildAShr) \
    X(LLVMBuildBitCast) X(LLVMBuildBr) X(LLVMBuildCall2) X(LLVMBuildCondBr) X(LLVMBuildExtractValue) X(LLVMBuildFAdd) \
    X(LLVMBuildFCmp) X(LLVMBuildFDiv) X(LLVMBuildFMul) X(LLVMBuildFPToSI) X(LLVMBuildFRem) X(LLVMBuildFSub) X(LLVMBuildICmp) X(LLVMBuildInBoundsGEP2) \
    X(LLVMBuildInsertValue) X(LLVMBuildIntToPtr) X(LLVMBuildInvoke2) X(LLVMBuildLandingPad) X(LLVMBuildLoad2) X(LLVMBuildLShr) \
    X(LLVMBuildMemSet) X(LLVMBuildMul) X(LLVMBuildNot) X(LLVMBuildOr) X(LLVMBuildPhi) X(LLVMBuildPtrToInt) \
    X(LLVMBuildResume) X(LLVMBuildRet) X(LLVMBuildRetVoid) X(LLVMBuildSDiv) X(LLVMBuildSelect) X(LLVMBuildSExt) \
    X(LLVMBuildShl) X(LLVMBuildSIToFP) X(LLVMBuildSRem) X(LLVMBuildStore) X(LLVMBuildStructGEP2) X(LLVMBuildSub) \
    X(LLVMBuildSwitch) X(LLVMBuildTrunc) X(LLVMBuildUDiv) X(LLVMBuildUnreachable) X(LLVMBuildXor) X(LLVMBuildZExt) X(LLVMGetAllocatedType) \
    X(LLVMInsertBasicBlockInContext) X(LLVMInsertIntoBuilder) X(LLVMInstructionRemoveFromParent) X(LLVMIsAAllocaInst) \
    X(LLVMConstArray2) X(LLVMConstInBoundsGEP2) X(LLVMConstInt) X(LLVMConstIntGetSExtValue) X(LLVMConstIntGetZExtValue) \
    X(LLVMConstNull) X(LLVMConstPointerNull) X(LLVMConstPtrToInt) X(LLVMConstReal) X(LLVMConstStringInContext) \
    X(LLVMConstStringInContext2) X(LLVMConstStructInContext) X(LLVMContextCreate) X(LLVMContextDispose) \
    X(LLVMContextSetDiscardValueNames) X(LLVMCountBasicBlocks) X(LLVMCreateBuilderInContext) \
    X(LLVMCreateEnumAttribute) X(LLVMCreateMemoryBufferWithMemoryRange) \
    X(LLVMCreatePassBuilderOptions) X(LLVMCreateStringAttribute) X(LLVMCreateTargetDataLayout) X(LLVMCreateTargetMachine) \
    X(LLVMDeleteFunction) X(LLVMDeleteGlobal) X(LLVMDisposeBuilder) X(LLVMDisposeErrorMessage) X(LLVMDisposeMemoryBuffer) \
    X(LLVMDisposeMessage) X(LLVMDisposeModule) X(LLVMDisposePassBuilderOptions) X(LLVMDisposeTargetData) \
    X(LLVMDisposeValueMetadataEntries) X(LLVMDoubleTypeInContext) X(LLVMFunctionType) \
    X(LLVMGetBasicBlockParent) X(LLVMGetBufferSize) X(LLVMGetBufferStart) X(LLVMGetComdat) X(LLVMGetDataLayoutStr) \
    X(LLVMGetDefaultTargetTriple) X(LLVMGetEntryBasicBlock) X(LLVMGetEnumAttributeAtIndex) \
    X(LLVMGetEnumAttributeKindForName) X(LLVMGetErrorMessage) X(LLVMGetFirstBasicBlock) X(LLVMGetFirstFunction) \
    X(LLVMGetFirstGlobal) X(LLVMGetFirstInstruction) X(LLVMGetFirstUse) X(LLVMGetGlobalParent) X(LLVMGetInitializer) X(LLVMGetInlineAsm) \
    X(LLVMGetInsertBlock) X(LLVMGetIntTypeWidth) X(LLVMGetLinkage) X(LLVMGetMDKindIDInContext) X(LLVMGetModuleContext) \
    X(LLVMGetModuleDataLayout) X(LLVMGetNamedFunction) X(LLVMGetNamedGlobal) X(LLVMGetNextBasicBlock) \
    X(LLVMGetNextFunction) X(LLVMGetNextGlobal) X(LLVMGetNextInstruction) X(LLVMGetNumOperands) X(LLVMGetOperand) \
    X(LLVMGetOrInsertComdat) X(LLVMGetParam) X(LLVMGetReturnType) X(LLVMGetSection) X(LLVMGetTarget) \
    X(LLVMGetTargetFromTriple) X(LLVMGetTypeContext) X(LLVMGetTypeKind) X(LLVMGetUndef) X(LLVMGetUnnamedAddress) \
    X(LLVMGetValueName) X(LLVMGetValueName2) X(LLVMGlobalCopyAllMetadata) X(LLVMGlobalGetValueType) \
    X(LLVMGlobalSetMetadata) X(LLVM_NATIVE_ASMPRINTER) X(LLVM_NATIVE_TARGET) \
    X(LLVM_NATIVE_TARGETINFO) X(LLVM_NATIVE_TARGETMC) X(LLVMInitializeWebAssemblyAsmPrinter) \
    X(LLVMInitializeWebAssemblyTarget) X(LLVMInitializeWebAssemblyTargetInfo) X(LLVMInitializeWebAssemblyTargetMC) \
    X(LLVMInt1TypeInContext) X(LLVMInt32TypeInContext) X(LLVMInt64TypeInContext) X(LLVMInt8TypeInContext) X(LLVMIntTypeInContext) \
    X(LLVMIsABlockAddress) X(LLVMIsAConstantInt) X(LLVMIsAFunction) X(LLVMIsAGlobalValue) X(LLVMIsALandingPadInst) X(LLVMIsDeclaration) \
    X(LLVMIsGlobalConstant) X(LLVMIsNull) X(LLVMIsThreadLocal) X(LLVMLinkModules2) X(LLVMMDNodeInContext2) \
    X(LLVMModuleCreateWithNameInContext) X(LLVMParseBitcodeInContext2) X(LLVMPassBuilderOptionsSetMergeFunctions) \
    X(LLVMPointerSize) X(LLVMPointerTypeInContext) X(LLVMPositionBuilderAtEnd) X(LLVMPositionBuilderBefore) \
    X(LLVMPrintModuleToFile) X(LLVMPrintTypeToString) X(LLVMRemoveStringAttributeAtIndex) X(LLVMReplaceAllUsesWith) \
    X(LLVMRunPasses) X(LLVMSetAlignment) X(LLVMSetCleanup) X(LLVMSetComdat) X(LLVMSetComdatSelectionKind) \
    X(LLVMSetDataLayout) X(LLVMSetGlobalConstant) X(LLVMSetInitializer) X(LLVMSetLinkage) X(LLVMSetModuleDataLayout) \
    X(LLVMSetOrdering) X(LLVMSetPersonalityFn) X(LLVMSetSection) X(LLVMSetTarget) X(LLVMSetUnnamedAddress) \
    X(LLVMSetValueName2) X(LLVMSetVisibility) X(LLVMSetVolatile) X(LLVMSizeOf) X(LLVMStructTypeInContext) \
    X(LLVMTargetMachineEmitToMemoryBuffer) X(LLVMTypeOf) X(LLVMValueMetadataEntriesGetKind) X(LLVMVerifyFunction) \
    X(LLVMVerifyModule) X(LLVMVoidTypeInContext) X(LLVMWriteBitcodeToMemoryBuffer)

#ifdef __APPLE__
#define NAMED(name) "_" name
#define SHARED_LLVM AVRA_LLVM_PREFIX "/lib/libLLVM.dylib"
#define ADDRESS(reg, name) "adrp " reg ", " NAMED(name) "@PAGE\n add " reg ", " reg ", " NAMED(name) "@PAGEOFF\n"
#define HIDDEN(name) ".private_extern " NAMED(name) "\n"
#else
#define NAMED(name) name
#define SHARED_LLVM AVRA_LLVM_PREFIX "/lib/libLLVM.so"
#define ADDRESS(reg, name) "adrp " reg ", " name "\n add " reg ", " reg ", :lo12:" name "\n"
#define HIDDEN(name) ".hidden " name "\n"
#endif

// Where each fn stands: in `avra_llvm_first`, which loads LLVM and fills every one, until a call has been made.
void avra_llvm_first(void);
#define STANDS_AT(fn) STANDS_AT_(fn)
#define STANDS_AT_(fn) __attribute__((used, visibility("hidden"))) void* at_##fn = (void*)avra_llvm_first;
LLVM_CALLED(STANDS_AT)

// Each fn under LLVM's own name, going to where it stands. The address of its place rides a register no argument is in, so
// the first call can be taken up again once it is filled.
#if defined(__aarch64__)
#define GOES_ON(fn) GOES_ON_(fn)
#define GOES_ON_(fn) ".globl " NAMED(#fn) "\n" HIDDEN(#fn) ".p2align 2\n" NAMED(#fn) ":\n" \
    ADDRESS("x17", "at_" #fn) "ldr x16, [x17]\n br x16\n"
__asm__(".text\n" LLVM_CALLED(GOES_ON)
    ".globl " NAMED("avra_llvm_first") "\n" HIDDEN("avra_llvm_first") ".p2align 2\n" NAMED("avra_llvm_first") ":\n"
    "stp x29, x30, [sp, #-224]!\n mov x29, sp\n"
    "stp x0, x1, [sp, #16]\n stp x2, x3, [sp, #32]\n stp x4, x5, [sp, #48]\n stp x6, x7, [sp, #64]\n stp x8, x17, [sp, #80]\n"
    "stp q0, q1, [sp, #96]\n stp q2, q3, [sp, #128]\n stp q4, q5, [sp, #160]\n stp q6, q7, [sp, #192]\n"
    "bl " NAMED("avra_llvm_load") "\n"
    "ldp q6, q7, [sp, #192]\n ldp q4, q5, [sp, #160]\n ldp q2, q3, [sp, #128]\n ldp q0, q1, [sp, #96]\n"
    "ldp x8, x17, [sp, #80]\n ldp x6, x7, [sp, #64]\n ldp x4, x5, [sp, #48]\n ldp x2, x3, [sp, #32]\n ldp x0, x1, [sp, #16]\n"
    "ldp x29, x30, [sp], #224\n ldr x16, [x17]\n br x16\n");
#elif defined(__x86_64__)
#define GOES_ON(fn) GOES_ON_(fn)
#define GOES_ON_(fn) ".globl " NAMED(#fn) "\n" HIDDEN(#fn) ".p2align 4\n" NAMED(#fn) ":\n" \
    "leaq " NAMED("at_" #fn) "(%rip), %r11\n jmpq *(%r11)\n"
__asm__(".text\n" LLVM_CALLED(GOES_ON)
    ".globl " NAMED("avra_llvm_first") "\n" HIDDEN("avra_llvm_first") ".p2align 4\n" NAMED("avra_llvm_first") ":\n"
    "pushq %rbp\n movq %rsp, %rbp\n pushq %rax\n pushq %rdi\n pushq %rsi\n pushq %rdx\n pushq %rcx\n pushq %r8\n pushq %r9\n pushq %r11\n"
    "subq $128, %rsp\n"
    "movups %xmm0, (%rsp)\n movups %xmm1, 16(%rsp)\n movups %xmm2, 32(%rsp)\n movups %xmm3, 48(%rsp)\n"
    "movups %xmm4, 64(%rsp)\n movups %xmm5, 80(%rsp)\n movups %xmm6, 96(%rsp)\n movups %xmm7, 112(%rsp)\n"
    "callq " NAMED("avra_llvm_load") "\n"
    "movups 112(%rsp), %xmm7\n movups 96(%rsp), %xmm6\n movups 80(%rsp), %xmm5\n movups 64(%rsp), %xmm4\n"
    "movups 48(%rsp), %xmm3\n movups 32(%rsp), %xmm2\n movups 16(%rsp), %xmm1\n movups (%rsp), %xmm0\n"
    "addq $128, %rsp\n"
    "popq %r11\n popq %r9\n popq %r8\n popq %rcx\n popq %rdx\n popq %rsi\n popq %rdi\n popq %rax\n popq %rbp\n jmpq *(%r11)\n");
#else
#error "no way is written here to a library's fn on this machine"
#endif

// No LLVM to emit with, and why: said on stderr, and the process ends as a trap does.
static _Noreturn void unloadable(const char* what) {
    fprintf(stderr, "LLVM cannot be loaded: %s\n", what ? what : "its library names no reason");
    exit(2);
}

static void* held_by(void* library, const char* name) {
    void* at = dlsym(library, name);
    if (!at) unloadable(dlerror());
    return at;
}

// THE LLVM LOADED IS THE ONE THIS WAS COMPILED AGAINST. Another's is refused, never emitted with: an object is named by
// the version answered here, which loads nothing.
void LLVMGetVersion(unsigned* major, unsigned* minor, unsigned* patch) {
    *major = LLVM_VERSION_MAJOR;
    *minor = LLVM_VERSION_MINOR;
    *patch = LLVM_VERSION_PATCH;
}

static void same_version(void* library) {
    void (*version_of)(unsigned*, unsigned*, unsigned*) = (void (*)(unsigned*, unsigned*, unsigned*))held_by(library, "LLVMGetVersion");
    unsigned major, minor, patch;
    version_of(&major, &minor, &patch);
    if (major == LLVM_VERSION_MAJOR && minor == LLVM_VERSION_MINOR && patch == LLVM_VERSION_PATCH) return;
    char said[512];
    snprintf(said, sizeof said, SHARED_LLVM " is %u.%u.%u, and this compiler was built against " LLVM_VERSION_STRING " — build it again",
        major, minor, patch);
    unloadable(said);
}

static void filled(void) {
    void* library = dlopen(SHARED_LLVM, RTLD_NOW | RTLD_LOCAL);
    if (!library) unloadable(dlerror());
    same_version(library);
#define FILLED(fn) FILLED_(fn)
#define FILLED_(fn) __atomic_store_n(&at_##fn, held_by(library, #fn), __ATOMIC_RELEASE);
    LLVM_CALLED(FILLED)
}

// Every fn's place filled, once for the process.
__attribute__((used, visibility("hidden"))) void avra_llvm_load(void) {
    static pthread_once_t once = PTHREAD_ONCE_INIT;
    pthread_once(&once, filled);
}
#endif

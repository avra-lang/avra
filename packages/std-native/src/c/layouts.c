// HOW VALUES LIE IN MEMORY, as the header that says it stood when this was compiled: text, ended by a zero. A dependency rule
// names an embedded file, so an edit of it compiles this again.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wc23-extensions"
static const unsigned char layouts[] = {
#embed "../../../../runtime/avra_box.h"
    , 0
};
#pragma clang diagnostic pop
const void* avra_llvm_layouts(void) { return layouts; }

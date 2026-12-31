// The linker of a compiler that carries lld, beside an lld that says back each word it is given, for a page where a third word is given.
#include "../../c/std_link.c"

LldResult lld_main(LldWords words, void* out, void* err, LldDrivers drivers) {
    for (size_t i = 1; i < words.length; i++) fprintf(stderr, "%s\n", words.data[i]);
    return (LldResult){ drivers.length == 1 && drivers.data->link == (strcmp(words.data[0], "wasm-ld") ? lld_driver : lld_page_driver) && out == stderr && err == stderr ? 0 : 1, true };
}

bool lld_driver(LldWords words, void* out, void* err, bool early, bool quiet) { return true; }

bool lld_page_driver(LldWords words, void* out, void* err, bool early, bool quiet) { return true; }

void* lld_errs(void) { return stderr; }

int main(int count, char** words) { return count >= 3 ? (int)avra_link_lld(words[1], words[2], count - 3) : 3; }

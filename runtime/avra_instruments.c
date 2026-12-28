// AN INSTRUMENT ASKED OF A PROGRAM THAT CARRIES NONE IS TOLD, once, as the program begins, and it runs on. One built with
// its instruments answers for itself, and a page has no environment to ask by.
#include "avra_runtime.h"
#include "avra_platform.h"

#if AVRA_INSTRUMENTS || defined(__wasm32__)
void avra_instruments_told(void) {}
#else
#include "avra_settings.h"

void avra_instruments_told(void) {
    static const char asked[][16] = { AVRA_SET_RC_GUARD, AVRA_SET_MEM_STATS, AVRA_SET_MEM_TOLD, AVRA_SET_ALIAS_LOG, AVRA_SET_MAP_STATS };
    int any = getenv(AVRA_SET_HASH_SEED) != NULL;
    for (size_t i = 0; i < sizeof asked / sizeof *asked; i++) any |= avra_setting_switch(asked[i], 0);
    if (any)
        avra_say("avra: this finished program carries none of the runtime's instruments: a development build has them, or one made `--instruments`\n");
}
#endif

/* @std/password's OWN C: Argon2id over its authors' reference C, vendored. Upstream fills the memory in one call, for which
   every other task of the thread would wait; here a quarter of a pass is one call, and the loop is the caller's. What is
   filled, and how, is upstream's own. No box is minted here. */
#include <stdlib.h>
#include <string.h>
#include "std_password.h"
#include "argon2/src/encoding.h"

/* The text of `n` octets as upstream reads one of Argon2id, into `c`, whose buffers hold TEXT_MOST octets each; 0 where it
   is none as the standard stands today. */
static int text_read(argon2_context* c, const char* text, int64_t n) {
    if (n >= TEXT_MOST || (int64_t)strlen(text) != n) return 0;
    c->saltlen = c->outlen = TEXT_MOST;
    return decode_string(c, text, Argon2_id) == ARGON2_OK && c->version == ARGON2_VERSION_NUMBER;
}

PasswordWork* password_started(PasswordWork* w) {
    argon2_context* c = &w->asked;
    if (validate_inputs(c) == ARGON2_OK) {
        uint32_t segment = c->m_cost / (c->lanes * ARGON2_SYNC_POINTS);
        w->filled = (argon2_instance_t){
            .version = c->version, .passes = c->t_cost, .type = Argon2_id,
            .segment_length = segment, .lane_length = segment * ARGON2_SYNC_POINTS,
            .memory_blocks = segment * ARGON2_SYNC_POINTS * c->lanes, .lanes = c->lanes, .threads = 1,
        };
        if (initialize(&w->filled, c) == ARGON2_OK) return w;
    }
    free(w);
    return NULL;
}

/* A hash of the `n` octets at `password` begun, with `salt`, `m` KiB passed over `t` times in `p` lanes; NULL where the
   system gave it no memory. */
PasswordWork* avra_password_begun(const uint8_t* password, int64_t n, const uint8_t* salt, int64_t salt_n, int64_t t, int64_t m, int64_t p) {
    PasswordWork* w = calloc(1, sizeof *w);
    if (!w || salt_n > TEXT_MOST) { free(w); return NULL; }
    memcpy(w->salt, salt, (size_t)salt_n);
    w->asked = (argon2_context){
        .out = w->out, .outlen = HASH_LEN, .pwd = (uint8_t*)password, .pwdlen = (uint32_t)n,
        .salt = w->salt, .saltlen = (uint32_t)salt_n,
        .t_cost = (uint32_t)t, .m_cost = (uint32_t)m, .lanes = (uint32_t)p, .threads = 1, .version = ARGON2_VERSION_NUMBER,
    };
    return password_started(w);
}

/* A hash of the `n` octets at `password` begun as the one of `text` was made, to be held to it; NULL as above. */
PasswordWork* avra_password_begun_again(const char* text, int64_t text_n, const uint8_t* password, int64_t n) {
    PasswordWork* w = calloc(1, sizeof *w);
    if (!w) return NULL;
    w->asked.salt = w->salt;
    w->asked.out = w->kept;
    if (!text_read(&w->asked, text, text_n)) { free(w); return NULL; }
    w->asked.out = w->out;
    w->asked.pwd = (uint8_t*)password;
    w->asked.pwdlen = (uint32_t)n;
    return password_started(w);
}

/* The next quarter of a pass filled: 1 while more is to come, 0 once the hash is made. The password is not read here. */
int64_t avra_password_filled(PasswordWork* w) {
    argon2_instance_t* i = &w->filled;
    uint64_t slices = (uint64_t)i->passes * ARGON2_SYNC_POINTS;
    if (w->slice == slices) return 0;
    for (uint32_t lane = 0; lane < i->lanes; lane++)
        fill_segment(i, (argon2_position_t){ (uint32_t)(w->slice / ARGON2_SYNC_POINTS), lane, (uint8_t)(w->slice % ARGON2_SYNC_POINTS), 0 });
    if (++w->slice < slices) return 1;
    finalize(&w->asked, i);
    i->memory = NULL;
    return 0;
}

/* Whether the hash made is the one its text holds, in a time that says nothing of where the two part. */
int64_t avra_password_same(const PasswordWork* w) {
    volatile uint8_t parted = 0;
    for (uint32_t i = 0; i < w->asked.outlen; i++) parted |= w->out[i] ^ w->kept[i];
    return parted == 0;
}

/* The standard's text of the hash made, which `w` holds; NULL where it does not fit. */
const char* avra_password_text(PasswordWork* w) {
    return encode_string(w->text, sizeof w->text, &w->asked, Argon2_id) == ARGON2_OK ? w->text : NULL;
}

/* How long that text is. */
int64_t avra_password_text_len(const PasswordWork* w) { return (int64_t)strlen(w->text); }

/* `w` let go, made or not, and what it held of the password wiped. */
void avra_password_ended(PasswordWork* w) {
    if (w->filled.memory) free_memory(&w->asked, (uint8_t*)w->filled.memory, w->filled.memory_blocks, sizeof(block));
    secure_wipe_memory(w, sizeof *w);
    free(w);
}

/* What the hash of `text` was made at: its KiB of memory, or how many times it passed over them. -1 where it is no hash's
   text, or holds less salt or hash than one of ours. */
static int64_t cost(const char* text, int64_t n, int memory) {
    uint8_t salt[TEXT_MOST], out[TEXT_MOST];
    argon2_context c = { .salt = salt, .out = out };
    if (!text_read(&c, text, n) || c.saltlen < SALT_LEN || c.outlen < HASH_LEN) return -1;
    return memory ? c.m_cost : c.t_cost;
}
int64_t avra_password_memory(const char* text, int64_t n) { return cost(text, n, 1); }
int64_t avra_password_passes(const char* text, int64_t n) { return cost(text, n, 0); }

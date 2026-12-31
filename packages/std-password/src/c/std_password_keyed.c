/* Argon2id with a key and with data beside the password, which RFC 9106's own vector has and no hash of ours: what is filled
   a quarter of a pass at a time is held to that vector by it, in every form it is built. */
#include <stdlib.h>
#include <string.h>
#include "std_password.h"

/* A hash begun as `avra_password_begun` begins one, with `key` and `beside` too. */
PasswordWork* avra_password_begun_keyed(const uint8_t* password, int64_t n, const uint8_t* salt, int64_t salt_n, const uint8_t* key, int64_t key_n, const uint8_t* beside, int64_t beside_n, int64_t t, int64_t m, int64_t p) {
    PasswordWork* w = calloc(1, sizeof *w);
    if (!w) return NULL;
    w->asked = (argon2_context){
        .out = w->out, .outlen = HASH_LEN,
        .pwd = (uint8_t*)password, .pwdlen = (uint32_t)n,
        .salt = (uint8_t*)salt, .saltlen = (uint32_t)salt_n,
        .secret = (uint8_t*)key, .secretlen = (uint32_t)key_n,
        .ad = (uint8_t*)beside, .adlen = (uint32_t)beside_n,
        .t_cost = (uint32_t)t, .m_cost = (uint32_t)m, .lanes = (uint32_t)p, .threads = 1, .version = ARGON2_VERSION_NUMBER,
    };
    return password_started(w);
}

/* The HASH_LEN octets of the hash made. */
const uint8_t* avra_password_octets(const PasswordWork* w) { return w->out; }

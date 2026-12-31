/* One Argon2id hash in the making, as the package's own C units share it. */
#ifndef STD_PASSWORD_H
#define STD_PASSWORD_H

#include <stdint.h>
#include "argon2.h"
#include "argon2/src/core.h"

/* The longest text of a hash read, and the octets of the salt and of the hash one of ours holds. */
enum { TEXT_MOST = 512, SALT_LEN = 16, HASH_LEN = 32 };

/* `asked` holds the inputs, `filled` the memory; `kept` is the hash a check holds this one to. `slice` is the next quarter
   of a pass to fill. */
typedef struct {
    argon2_context asked;
    argon2_instance_t filled;
    uint64_t slice;
    uint8_t salt[TEXT_MOST], out[TEXT_MOST], kept[TEXT_MOST];
    char text[TEXT_MOST];
} PasswordWork;

/* `w`, whose inputs stand in `asked`, with its memory made and its first blocks filled; NULL, and `w` freed, where
   upstream refuses the inputs or the system gave no memory. */
PasswordWork* password_started(PasswordWork* w);

#endif

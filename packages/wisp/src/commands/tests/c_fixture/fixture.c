/* The externs keeper's own cases: each function below is a shape a rule judges. */
typedef unsigned long size_t;
char *getenv(const char *name);
void *fopen(const char *path, const char *mode);
int fputs(const char *s, void *f);
void *opendir(const char *path);
void avra_rc_retain(void *p);
char *sized_box(size_t n, size_t size);
size_t str_len(const char *s);

static const char *str_static(const char *s) { char *b = sized_box(1, 1); return b; }
static const char *str_owned(const char *s, size_t n) { char *b = sized_box(n, 1); return b; }
static const char *float_text(double d) { char buf[40]; return str_owned(buf, 3); }
const char *answers_minted(long bits) { return float_text(1.0); }
long one_liner(long a, long b) { return a + b; }
const char *answers_immortal(void) { return str_static("x"); }
long answers_a_number(long x) { return x + 1; }

void keeps_stored(void *a, void *v) { avra_rc_retain(v); }
void *keeps_answered(void *p) { avra_rc_retain(p); return p; }
void *keeps_nothing(void *a, void *v) { return a; }

long resolves_env(const char *n) { return getenv(n) != 0; }
long resolves_file(const char *p) { return fopen(p, "r") != 0; }
long resolves_dir(const char *p) { return opendir(p) != 0; }
long no_text_seat(void *a, long i) { return i; }
long writes_only(const char *s) { return fputs(s, 0); }
long reads_own_bytes(const char *s) { return (long)str_len(s); }

static long opens_helper(const char *p) { return fopen(p, "r") != 0; }
long ends_through_helper(const char *p) { return opens_helper(p); }
long hands_none(const char *p) { return opens_helper("fixed"); }

const char *answers_text(long n) { return 0; }
void *answers_box(long n) { return 0; }
long seats_text(const char *s, void *list) { return 0; }

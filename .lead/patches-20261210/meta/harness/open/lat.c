#define SRC "g.c"
#include SRC
static int64_t us(void){ struct timespec t; clock_gettime(CLOCK_MONOTONIC,&t); return t.tv_sec*1000000ll+t.tv_nsec/1000; }
int main(int c,char**v){ int n=atoi(v[2]); (void)c; int64_t big=0; for(int i=0;i<n;i++){ int64_t a=us(); Store*s=avra_engine_store_open(v[1]); int64_t t=us()-a; if(t>3000){ big++; if(big<12) printf("%lld us: gen %lld segments %lld fresh %lld scanned %lld tiers %lld\n",(long long)t,(long long)s->generation,(long long)s->count,(long long)s->fresh.used,(long long)s->scanned_octets,(long long)s->tier_count);} avra_engine_store_close(s); } printf("%lld over 3 ms of %d\n",(long long)big,n); }

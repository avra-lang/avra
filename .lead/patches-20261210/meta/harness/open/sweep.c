#include SRC
int main(int c,char**v){ (void)c; setvbuf(stdout,0,_IOLBF,0); Store*s=avra_engine_store_open(v[1]); avra_engine_store_sweeping(s);
 /* keep every fifth hash of the largest tier */
 int64_t kept=0; for(int64_t k=0;k<s->tier_count;k++){ Tier*t=&s->tiers[k]; const Slot*x=tier_slots(t); for(int64_t i=0;i<t->head.capacity;i+=4000) if(!empty(&x[i])){ avra_engine_store_kept_anew(s,x[i].high,x[i].low); kept++; } }
 int64_t last=0, r, n=0, top=0; int64_t began=micros(); while(1){ s->hold_micros=0; int copying=s->copy>=0; int64_t a=micros(); int u=0; if(n%40==3){ unmoved(s); u=1; a=micros()-a; printf("the check that nothing moved, alone: %lld us\n",(long long)a); } r=avra_engine_store_swept(s); if(s->hold_micros>top) top=s->hold_micros; if(s->hold_micros>4000){ printf("hold %lld: %lld us%s\n",(long long)n,(long long)s->hold_micros,copying?" (placing the copy)":""); } n++; if(r!=1) break; }
 printf("longest %lld us; ended %lld after %lld ms, kept %lld, went %lld in %lld holds\n",(long long)top,(long long)r,(long long)(micros()-began)/1000,(long long)kept,(long long)s->swept,(long long)s->holds); avra_engine_store_close(s); }

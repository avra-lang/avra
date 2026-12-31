/* Opens the store at argv[2], compiled with the store's C under SRC.
   time <dir> <n>      n opens, each timed, and what standing open costs
   dump <dir> <file>   every hash the store finds: its words, kind, when named, its segment's name hashed, its offset
   check <dir> <file>  that this store finds every hash of a dump, at a record that is the same */
#include SRC
static int64_t now_us(void){ struct timespec t; clock_gettime(CLOCK_MONOTONIC,&t); return (int64_t)t.tv_sec*1000000+t.tv_nsec/1000; }
typedef struct { int64_t high, low, kind, written, name, offset; } Told;
static int64_t told_hash(const char* n){ uint64_t h=1469598103934665603ull; for(;*n;n++) h=(h^(uint8_t)*n)*1099511628211ull; return (int64_t)h; }
static int told(Store* s, int64_t high, int64_t low, Told* t){
  Slot at; if(!found(s,high,low,&at)) return 0;
#ifdef SLOT_SEGMENT
  int64_t seg=slot_segment(at), off=slot_offset(at);
#else
  int64_t seg=at.segment, off=at.offset;
#endif
  Segment* g=&s->segments[seg]; if(!record_mapped(g,off)) return 0;
  const uint8_t* r=g->map+off;
  if(word(r+16)!=high||word(r+24)!=low){ printf("WRONG RECORD at %s+%lld\n",g->name,(long long)off); exit(2); }
  *t=(Told){high,low,word(r+8),word(r+8)==NAMED?word(r+HEADER+16):0,told_hash(g->name),off}; return 1; }
static Segment* by_name(Store* s,int64_t h){ static int32_t* t; static int64_t cap=1<<14; if(!t){ t=malloc(cap*4); memset(t,255,cap*4); for(int64_t i=0;i<s->count;i++){ int64_t k=told_hash(s->segments[i].name)&(cap-1); while(t[k]>=0) k=(k+1)&(cap-1); t[k]=i; } } for(int64_t k=h&(cap-1);t[k]>=0;k=(k+1)&(cap-1)) if(told_hash(s->segments[t[k]].name)==h) return &s->segments[t[k]]; return 0; }
int main(int c __attribute__((unused)),char**v){
  if(!strcmp(v[1],"time")){ for(int i=0;i<atoi(v[3]);i++){ int64_t a=now_us(); Store* s=avra_engine_store_open(v[2]); int64_t b=now_us(); printf("open %lld us, fresh %lld, scanned %lld, segments %lld",(long long)(b-a),(long long)s->fresh.used,(long long)s->scanned_octets,(long long)s->count); a=now_us(); avra_engine_store_close(s); printf(", close %lld us\n",(long long)(now_us()-a)); } return 0; }
  struct rlimit l={20000,20000}; setrlimit(RLIMIT_NOFILE,&l);
  Store* s=avra_engine_store_open(v[2]); Told t;
#ifndef SLOT_SEGMENT
  if(!strcmp(v[1],"dump")){ FILE* f=fopen(v[3],"wb"); int64_t n=0; const Slot* x=index_slots(s);
    for(int64_t i=0;i<s->index_capacity;i++) if(!empty(&x[i])&&!probe(s->fresh.slots,s->fresh.capacity,x[i].high,x[i].low)&&told(s,x[i].high,x[i].low,&t)){ fwrite(&t,sizeof t,1,f); n++; }
    for(int64_t i=0;i<s->fresh.capacity;i++) if(!empty(&s->fresh.slots[i])&&told(s,s->fresh.slots[i].high,s->fresh.slots[i].low,&t)){ fwrite(&t,sizeof t,1,f); n++; }
    fclose(f); printf("%lld hashes\n",(long long)n); return 0; }
#endif
  FILE* f=fopen(v[3],"rb"); Told w; int64_t n=0,lost=0,moved=0,wrong=0,older=0,newer=0, other=0, ownfile=0;
  while(fread(&w,sizeof w,1,f)==1){ n++; if(!told(s,w.high,w.low,&t)){ lost++; continue; }
    if(t.name==w.name&&t.offset==w.offset) continue; moved++; if(t.kind!=w.kind) wrong++; if(t.written<w.written) older++; if(t.written>w.written){ newer++; continue; }
    Segment *a=by_name(s,w.name),*b=by_name(s,t.name); if(!a||!record_mapped(a,w.offset)||!record_mapped(b,t.offset)){ other++; continue; }
    const uint8_t*x=a->map+w.offset,*y=b->map+t.offset; if(word(x)!=word(y)) other++; else if(w.kind==OWN_FILE) ownfile++; else if(memcmp(x,y,HEADER+word(x))){ other++; int64_t z=0,zy=0,d=0,nn=word(x); for(int64_t i=0;i<nn;i++){ z+=!x[32+i]; zy+=!y[32+i]; d+=x[32+i]!=y[32+i]; } printf("%llx len %lld kind %lld: old %s@%lld zeros %lld of it; new %s@%lld zeros %lld; differ %lld written %lld\n",(long long)w.high,(long long)nn,(long long)w.kind,a->name,(long long)w.offset,(long long)z,b->name,(long long)t.offset,(long long)zy,(long long)d,(long long)w.written); } }
  printf("%lld hashes: lost %lld, at another record %lld (wrong kind %lld, older name %lld, newer name %lld); of the rest %lld own one file by their hash, %lld hold other octets\n",(long long)n,(long long)lost,(long long)moved,(long long)wrong,(long long)older,(long long)newer,(long long)ownfile,(long long)other); return other|| lost||wrong||older; }

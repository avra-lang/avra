// throwaway spike: patch <base> <out> <index> <obj...> ; index: <base> made by `index`
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/clonefile.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <mach-o/reloc.h>
#include <mach-o/arm64/reloc.h>
#include <mach-o/fixup-chains.h>
#include <CommonCrypto/CommonDigest.h>
#include <libkern/OSByteOrder.h>
#include <time.h>
typedef uint16_t u16; typedef uint64_t u64; typedef uint32_t u32; typedef uint8_t u8;
#define DIE(...) do{fprintf(stderr,"REFUSED: " __VA_ARGS__);fputc('\n',stderr);exit(3);}while(0)
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1e3+t.tv_nsec/1e6;}
static u64 h(const char*s){u64 x=0xcbf29ce484222325ull;for(;*s;s++)x=(x^(u8)*s)*0x100000001b3ull;return x;}
typedef struct{u64 key,addr,nl;}Row; // addr of the symbol, stub or got slot; nl: file offset of its nlist
enum{SYM=0,STUB=1,GOT=2};
static u64 key(const char*n,int k){return h(n)*4+k;}
static int cmp(const void*a,const void*b){u64 x=((Row*)a)->key,y=((Row*)b)->key;return x<y?-1:x>y;}
static u8*map(const char*p,size_t*n,int prot){int f=open(p,O_RDONLY);struct stat s;if(f<0||fstat(f,&s))DIE("open %s",p);*n=s.st_size;u8*m=mmap(0,*n,prot,MAP_PRIVATE,f,0);close(f);return m;}
static struct section_64*sect(u8*b,const char*g,const char*s,struct segment_command_64**sg){
 struct mach_header_64*H=(void*)b;u8*p=(u8*)(H+1);
 for(u32 i=0;i<H->ncmds;i++){struct load_command*l=(void*)p;if(l->cmd==LC_SEGMENT_64){struct segment_command_64*q=(void*)p;struct section_64*t=(void*)(q+1);
  for(u32 j=0;j<q->nsects;j++)if(!strncmp(t[j].segname,g,16)&&!strncmp(t[j].sectname,s,16)){if(sg)*sg=q;return t+j;}}p+=l->cmdsize;}return 0;}
static void*cmdof(u8*b,u32 c){struct mach_header_64*H=(void*)b;u8*p=(u8*)(H+1);for(u32 i=0;i<H->ncmds;i++){struct load_command*l=(void*)p;if(l->cmd==c)return l;p+=l->cmdsize;}return 0;}
static int mkindex(const char*base,const char*out){size_t n;u8*b=map(base,&n,PROT_READ);
 struct symtab_command*st=cmdof(b,LC_SYMTAB);struct dysymtab_command*dy=cmdof(b,LC_DYSYMTAB);
 struct nlist_64*nl=(void*)(b+st->symoff);char*str=(char*)b+st->stroff;u32*ind=(void*)(b+dy->indirectsymoff);
 Row*r=calloc(st->nsyms+dy->nindirectsyms+1,sizeof*r);size_t c=0;
 for(u32 i=0;i<st->nsyms;i++)if((nl[i].n_type&N_TYPE)==N_SECT&&(nl[i].n_type&(N_EXT|N_PEXT)))r[c++]=(Row){key(str+nl[i].n_un.n_strx,SYM),nl[i].n_value,(u8*)&nl[i]-b};
 struct section_64*s=sect(b,"__TEXT","__stubs",0);if(s)for(u32 i=0;i<s->size/s->reserved2;i++){u32 x=ind[s->reserved1+i];if(x<st->nsyms)r[c++]=(Row){key(str+nl[x].n_un.n_strx,STUB),s->addr+i*s->reserved2,0};}
 s=sect(b,"__DATA_CONST","__got",0);if(s)for(u32 i=0;i<s->size/8;i++){u32 x=ind[s->reserved1+i];if(x<st->nsyms)r[c++]=(Row){key(str+nl[x].n_un.n_strx,GOT),s->addr+i*8,0};}
 qsort(r,c,sizeof*r,cmp);size_t dup=0;for(size_t i=1;i<c;i++)dup+=r[i].key==r[i-1].key;
 int f=open(out,O_CREAT|O_TRUNC|O_WRONLY,0644);write(f,r,c*sizeof*r);close(f);printf("%zu rows, %zu duplicate keys, %zu bytes\n",c,dup,c*sizeof*r);return 0;}
static Row*ix;static size_t ixn;
static Row*find(const char*n,int k){u64 q=key(n,k);size_t lo=0,hi=ixn;while(lo<hi){size_t m=(lo+hi)/2;if(ix[m].key<q)lo=m+1;else hi=m;}return lo<ixn&&ix[lo].key==q?ix+lo:0;}
// the output file, written through a page cache of its own: touched 4K pages noted
static u8*O;static size_t On;static u8*touched;static int npages;
static struct segment_command_64*segs[16];static int nseg;
static u64 off(u64 a){for(int i=0;i<nseg;i++)if(a>=segs[i]->vmaddr&&a<segs[i]->vmaddr+segs[i]->filesize)return a-segs[i]->vmaddr+segs[i]->fileoff;DIE("no file offset for %llx",a);}
static void touch(u64 o,size_t n){for(u64 p=o>>12;p<=(o+n-1)>>12;p++)touched[p]=1;}
static void put(u64 o,const void*p,size_t n){if(!n)return;memcpy(O+o,p,n);touch(o,n);}
static struct{u64 code,codeEnd,data,dataEnd,eh,ehEnd;u64 dataStart;}R;
typedef struct{char*name;u64 addr,canon;}New;static New*news;static int nnews;
static u64 target(const char*n,int call){ // where a name stands: canonical for an address, newest for a call
 for(int i=0;i<nnews;i++)if(!strcmp(news[i].name,n))return call?news[i].addr:news[i].canon;
 Row*r=find(n,SYM);if(r)return r->addr;r=find(n,STUB);if(call&&r)return r->addr;return 0;}
typedef struct{u64 at;}Ptr;static u64*ptrs;static int nptrs;
static int cu64(const void*a,const void*b){u64 x=*(u64*)a,y=*(u64*)b;return x<y?-1:x>y;}
static void uleb(u8**p,u64 v){do{u8 b=v&127;v>>=7;*(*p)++=b|(v?128:0);}while(v);}
typedef struct{u8*o;size_t n;u64 at[16];struct section_64*s;int ns;struct nlist_64*nl;char*str;}Obj;
static u32 nsymsof(Obj*o){return ((struct symtab_command*)cmdof(o->o,LC_SYMTAB))->nsyms;}
static u64 symaddr(Obj*o,u32 i,int call){struct nlist_64*n=o->nl+i;if((n->n_type&N_TYPE)==N_SECT){if(n->n_type&N_EXT)return target(o->str+n->n_un.n_strx,call);return o->at[n->n_sect-1]+n->n_value-o->s[n->n_sect-1].addr;}return target(o->str+n->n_un.n_strx,call);}
int main(int c,char**v){
 if(!strcmp(v[1],"index"))return mkindex(v[2],v[3]);
 double t0=now();char tmp[1024];snprintf(tmp,sizeof tmp,"%s.next",v[2]);unlink(tmp);
 if(clonefile(v[1],tmp,0))DIE("clonefile");double t1=now();
 int f=open(tmp,O_RDWR);struct stat st;fstat(f,&st);On=st.st_size;O=mmap(0,On,PROT_READ|PROT_WRITE,MAP_PRIVATE,f,0);
 npages=(On>>12)+1;touched=calloc(npages,1);size_t xn;ix=(Row*)map(v[3],&xn,PROT_READ);ixn=xn/sizeof(Row);
 struct mach_header_64*H=(void*)O;u8*p=(u8*)(H+1);for(u32 i=0;i<H->ncmds;i++){struct load_command*l=(void*)p;if(l->cmd==LC_SEGMENT_64)segs[nseg++]=(void*)p;p+=l->cmdsize;}
 struct section_64*cs=sect(O,"__TEXT","__av_slack",0),*ds=sect(O,"__DATA","__av_slack",0),*es=sect(O,"__TEXT","__eh_frame",0);if(!cs||!ds)DIE("no slack");
 // the slack's own FDE: the last whose pc is the slack; found by walking (a kept fact in the product)
 u64 eh=0,ehl=0;for(u64 o=es->offset,e=o+es->size;o<e;){u32 l=*(u32*)(O+o);if(l>=524288){eh=o;ehl=l+4;break;}o+=l+4;}if(!eh)DIE("no eh slack");
 R.code=cs->addr+16;R.codeEnd=cs->addr+cs->size;R.data=R.dataStart=ds->addr;R.dataEnd=ds->addr+ds->size;R.eh=eh;R.ehEnd=eh+ehl;
 int no=c-4;char**paths=v+4;
 if(no==1&&paths[0][0]=='@'){size_t n;char*t=(char*)map(paths[0]+1,&n,PROT_READ|PROT_WRITE);paths=calloc(200000,8);no=0;for(char*q=strtok(t,"\n");q;q=strtok(0,"\n"))paths[no++]=q;}
 Obj*os=calloc(no,sizeof(Obj));news=calloc(no*2+1,sizeof(New));ptrs=calloc(1<<20,8);
 double t2=now();
 for(int k=0;k<no;k++){Obj*o=os+k;o->o=map(paths[k],&o->n,PROT_READ);struct segment_command_64*g=cmdof(o->o,LC_SEGMENT_64);o->s=(void*)(g+1);o->ns=g->nsects;
  struct symtab_command*y=cmdof(o->o,LC_SYMTAB);o->nl=(void*)(o->o+y->symoff);o->str=(char*)o->o+y->stroff;
  for(int i=0;i<o->ns;i++){struct section_64*s=o->s+i;u64 a=1ull<<s->align;int zero=(s->flags&SECTION_TYPE)==S_ZEROFILL;
   if(!strcmp(s->segname,"__LD"))continue;if(!strncmp(s->sectname,"__eh_frame",16))continue;
   if(!strcmp(s->segname,"__TEXT")){if(strncmp(s->sectname,"__text",16)&&strncmp(s->sectname,"__const",16)&&strncmp(s->sectname,"__literal",9))DIE("section %.16s",s->sectname);
    R.code=(R.code+a-1)&-a;o->at[i]=R.code;R.code+=s->size;if(R.code>R.codeEnd)DIE("code slack spent");put(off(o->at[i]),o->o+s->offset,s->size);}
   else if(!strcmp(s->segname,"__DATA")){if(strncmp(s->sectname,"__data",16)&&strncmp(s->sectname,"__bss",16)&&strncmp(s->sectname,"__const",16))DIE("section %.16s",s->sectname);
    R.data=(R.data+a-1)&-a;o->at[i]=R.data;R.data+=s->size;if(R.data>R.dataEnd)DIE("data slack spent");
    if(zero){static u8 z[65536];if(s->size>sizeof z)DIE("bss");put(off(o->at[i]),z,s->size);}else put(off(o->at[i]),o->o+s->offset,s->size);}
   else DIE("segment %.16s",s->segname);}
  for(u32 i=0;i<y->nsyms;i++){struct nlist_64*n=o->nl+i;if((n->n_type&N_EXT)&&(n->n_type&N_TYPE)==N_SECT){u64 a=o->at[n->n_sect-1]+n->n_value-o->s[n->n_sect-1].addr;char*nm=o->str+n->n_un.n_strx;Row*r=find(nm,SYM);news[nnews++]=(New){nm,a,r?r->addr:a};
    if(r){u32 b=0x14000000|(((a-r->addr)>>2)&0x3ffffff);put(off(r->addr),&b,4);if(r->nl)put(r->nl+offsetof(struct nlist_64,n_value),&a,8);}}}
 }
 double t3=now();long rel=0;
 for(int k=0;k<no;k++){Obj*o=os+k;for(int i=0;i<o->ns;i++){struct section_64*s=o->s+i;if(!o->at[i]||!s->nreloc)continue;struct relocation_info*r=(void*)(o->o+s->reloff);int64_t add=0;
   for(u32 j=0;j<s->nreloc;j++){u64 P=o->at[i]+r[j].r_address;u64 fo=off(P);rel++;
    if(r[j].r_type==ARM64_RELOC_ADDEND){add=((int64_t)r[j].r_symbolnum<<40)>>40;continue;}
    if(!r[j].r_extern)DIE("a section relocation");const char*nm=o->str+o->nl[r[j].r_symbolnum].n_un.n_strx;u32 w=*(u32*)(O+fo);
    switch(r[j].r_type){
    case ARM64_RELOC_BRANCH26:{u64 T=symaddr(o,r[j].r_symbolnum,1);if(!T)DIE("unbound call %s",nm);int64_t d=T+add-P;if(d>=(1<<27)||d<-(1<<27))DIE("reach");w=(w&0xfc000000)|((d>>2)&0x3ffffff);break;}
    case ARM64_RELOC_PAGE21:case ARM64_RELOC_GOT_LOAD_PAGE21:{u64 T=symaddr(o,r[j].r_symbolnum,0);if(!T&&r[j].r_type==ARM64_RELOC_GOT_LOAD_PAGE21){Row*g=find(nm,GOT);if(g)T=g->addr;}if(!T)DIE("unbound %s",nm);int64_t d=(int64_t)((T+add)>>12)-(int64_t)(P>>12);w=(w&0x9f00001f)|((d&3)<<29)|(((d>>2)&0x7ffff)<<5);break;}
    case ARM64_RELOC_PAGEOFF12:{u64 T=symaddr(o,r[j].r_symbolnum,0);if(!T)DIE("unbound %s",nm);u32 x=(T+add)&0xfff;int sh=0;if((w&0x3b000000)==0x39000000){sh=w>>30;if(!sh&&(w&0x04800000)==0x04800000)sh=4;}if(x&((1<<sh)-1))DIE("unaligned page offset");w=(w&~(0xfffu<<10))|((x>>sh)<<10);break;}
    case ARM64_RELOC_GOT_LOAD_PAGEOFF12:{u64 T=symaddr(o,r[j].r_symbolnum,0);if(T){ // relaxed: ldr x,[x,#got] -> add x,x,#off
       if((w&0xffc00000)!=0xf9400000)DIE("a got load of another shape");w=0x91000000|((T&0xfff)<<10)|(w&0x3ff);}else{Row*g=find(nm,GOT);if(!g)DIE("unbound %s",nm);w=(w&~(0xfffu<<10))|(((g->addr&0xfff)>>3)<<10);}break;}
    case ARM64_RELOC_UNSIGNED:{if(r[j].r_length!=3||s->segname[2]!='D')DIE("a pointer outside data");u64 T=symaddr(o,r[j].r_symbolnum,0);if(!T)DIE("unbound %s",nm);T+=*(u64*)(O+fo);u64 vm=T-segs[1]->vmaddr;put(fo,&vm,8);ptrs[nptrs++]=P;add=0;continue;}
    default:DIE("relocation kind %d",r[j].r_type);}
    put(fo,&w,4);add=0;}}}
 // pointers in data join their page's chain; its start is in LINKEDIT
 qsort(ptrs,nptrs,8,cu64);
 struct linkedit_data_command*cf=cmdof(O,LC_DYLD_CHAINED_FIXUPS);struct dyld_chained_fixups_header*fh=(void*)(O+cf->dataoff);struct dyld_chained_starts_in_image*si=(void*)((u8*)fh+fh->starts_offset);
 int ws=-1;for(int i=0;i<nseg;i++)if(R.dataStart>=segs[i]->vmaddr&&R.dataStart<segs[i]->vmaddr+segs[i]->vmsize)ws=i;
 struct dyld_chained_starts_in_segment*sg=(void*)((u8*)si+si->seg_info_offset[ws]);if(sg->pointer_format!=DYLD_CHAINED_PTR_64_OFFSET||sg->page_size!=0x4000)DIE("chain format");
 u64 sv=segs[ws]->vmaddr;u32 p0=(R.dataStart-sv)>>14,p1=(R.data-sv+0x3fff)>>14;
 {int q=0;for(u32 pg=p0;pg<p1;pg++){u16 start=DYLD_CHAINED_PTR_START_NONE;while(q<nptrs&&((ptrs[q]-sv)>>14)==pg){u64 a=ptrs[q++];if(start==0xffff)start=(a-sv)&0x3fff;u64 nx=0;if(q<nptrs&&((ptrs[q]-sv)>>14)==pg)nx=(ptrs[q]-a)/4;u64 t=*(u64*)(O+off(a));u64 e=(t&0xfffffffffull)|(nx<<51);put(off(a),&e,8);}
   put((u8*)&sg->page_start[pg]-O,&start,2);}}
 // unwind: each unit's frame rows, its own where it has them, else none told here
 u64 e=R.eh;int fdes=0,compactOnly=0;
 for(int k=0;k<no;k++){Obj*o=os+k;int has=0;for(int i=0;i<o->ns;i++){struct section_64*s=o->s+i;if(strncmp(s->sectname,"__eh_frame",16))continue;has=1;
   if(e+s->size+8>R.ehEnd)DIE("unwind slack spent");memcpy(O+e,o->o+s->offset,s->size);
   // pc_begin of each FDE: pcrel 8 (SUBTRACTOR ltmp, UNSIGNED fn)
   struct relocation_info*r=(void*)(o->o+s->reloff);for(u32 j=0;j<s->nreloc;j++){if(r[j].r_type==ARM64_RELOC_SUBTRACTOR){struct relocation_info*u=r+j+1;u64 T=0;struct nlist_64*n=o->nl+u->r_symbolnum;T=o->at[n->n_sect-1]+n->n_value-o->s[n->n_sect-1].addr;
      u64 fo=e+r[j].r_address;u64 va=fo-segs[1]->fileoff+segs[1]->vmaddr;int64_t in=*(int64_t*)(O+fo);struct nlist_64*m=o->nl+r[j].r_symbolnum;u64 sub=e+(m->n_value-s->addr);u64 subva=sub-segs[1]->fileoff+segs[1]->vmaddr;int64_t x=T-subva+in;(void)va;memcpy(O+fo,&x,8);j++;fdes++;}else DIE("unwind relocation %d",r[j].r_type);}
   touch(e,s->size);e+=s->size;}
  if(!has){compactOnly++; // compact rows told as DWARF
    for(u32 i=0;i<(u32)nsymsof(o);i++){struct nlist_64*n=o->nl+i;if(!(n->n_type&N_EXT)||(n->n_type&N_TYPE)!=N_SECT)continue;struct section_64*ts=o->s+n->n_sect-1;if(strncmp(ts->sectname,"__text",16))continue;
     u32 enc=0,len=ts->size-(n->n_value-ts->addr);for(int q=0;q<o->ns;q++)if(!strncmp(o->s[q].sectname,"__compact_unwind",16))for(u32 z=0;z+32<=o->s[q].size;z+=32){u64 a=*(u64*)(o->o+o->s[q].offset+z);if(a==n->n_value){len=*(u32*)(o->o+o->s[q].offset+z+8);enc=*(u32*)(o->o+o->s[q].offset+z+12);}}
     u8 b[160]={0};u8*w=b;*(u32*)w=16;w+=4;*(u32*)w=0;w+=4;*w++=1;*w++='z';*w++='R';*w++=0;*w++=1;*w++=0x78;*w++=30;*w++=1;*w++=0x10;*w++=0x0c;*w++=31;*w++=0;
     u8*F=w;w+=4;*(u32*)w=(u32)(w-b);w+=4;u64 va=(e+(w-b))-segs[1]->fileoff+segs[1]->vmaddr;*(u64*)w=o->at[n->n_sect-1]+n->n_value-ts->addr-va;w+=8;*(u64*)w=len;w+=8;*w++=0;
     if((enc&0x0f000000)==0x04000000){*w++=0x0c;*w++=29;*w++=16;*w++=0x80|30;*w++=1;*w++=0x80|29;*w++=2;int sl=3;for(int q=0;q<5;q++)if(enc&(1<<q)){*w++=0x80|(19+2*q);*w++=sl++;*w++=0x80|(20+2*q);*w++=sl++;}for(int q=0;q<4;q++)if(enc&(0x100<<q)){*w++=0x05;*w++=72+2*q;*w++=sl++;*w++=0x05;*w++=73+2*q;*w++=sl++;}}
     else if((enc&0x0f000000)==0x02000000){if(enc&0xfff)DIE("a frameless row that saves");*w++=0x0e;uleb(&w,((enc>>12)&0xfff)*16);}
     else if(enc)DIE("compact row %x",enc);
     while((w-F)%8!=4)*w++=0;*(u32*)F=(u32)(w-F-4);size_t z=w-b;if(e+z+8>R.ehEnd)DIE("unwind slack spent");put(e,b,z);e+=z;}}
 }
 {u32 l=(u32)(R.ehEnd-e-4),z=0;put(e,&l,4);put(e+4,&z,4);touch(R.eh,4);} // the rest: one CIE's length, skipped
 // uuid, then the touched pages' hashes
 struct uuid_command*uu=cmdof(O,LC_UUID);if(uu){u64 x=h(paths[0])^(u64)no;put((u8*)uu->uuid-O,&x,8);}
 double t4=now();
 struct linkedit_data_command*sc=cmdof(O,LC_CODE_SIGNATURE);u8*sb=O+sc->dataoff;u32 nb=OSReadBigInt32(sb,8);if(nb!=1)DIE("signature shape");u8*cd=sb+OSReadBigInt32(sb,16);u32 ho=OSReadBigInt32(cd,16),ncs=OSReadBigInt32(cd,28),lim=OSReadBigInt32(cd,32);if(cd[36]!=32||cd[39]!=12)DIE("signature kind");
 int tp=0;size_t wrote=0;for(u32 i=0;i<ncs;i++)if(touched[i]){size_t n=(i+1)*4096ul>lim?lim-i*4096ul:4096;CC_SHA256(O+i*4096ul,(u32)n,cd+ho+32*i);tp++;}
 // pages of the signature that moved
 int dirtyData=tp;{for(u32 i=0;i<ncs;i++)if(touched[i])touched[((cd+ho+32*i)-O)>>12]|=2,touched[((cd+ho+32*i+31)-O)>>12]|=2;}
 double t5=now();
 for(int i=0;i<npages;){if(!touched[i]){i++;continue;}int j=i;while(j<npages&&touched[j])j++;size_t a=i*4096ul,n=(size_t)j*4096>On?On-a:(size_t)(j-i)*4096;if(pwrite(f,O+a,n,a)!=(ssize_t)n)DIE("write");wrote+=n;i=j;}
 close(f);double t6=now();if(rename(tmp,v[2]))DIE("rename");double t7=now();
 printf("units %d rel %ld ptrs %d fdes %d compact-only %d | code %llu data %llu eh %llu | pages %d wrote %zu\n",no,rel,nptrs,fdes,compactOnly,R.code-cs->addr,R.data-R.dataStart,e-R.eh,dirtyData,wrote);
 printf("ms: clone %.2f open+seek %.2f place %.2f relocate+chain+unwind %.2f hash %.2f write %.2f rename %.2f | total %.2f\n",t1-t0,t2-t1,t3-t2,t4-t3,t5-t4,t6-t5,t7-t6,t7-t0);
}

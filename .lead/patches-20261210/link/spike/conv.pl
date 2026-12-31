undef $/; $_=<STDIN>;
s{  compactOnly\+=!has;\}}{  if(!has){compactOnly++; // compact rows told as DWARF
    for(u32 i=0;i<(u32)nsymsof(o);i++){struct nlist_64*n=o->nl+i;if(!(n->n_type&N_EXT)||(n->n_type&N_TYPE)!=N_SECT)continue;struct section_64*ts=o->s+n->n_sect-1;if(strncmp(ts->sectname,"__text",16))continue;
     u32 enc=0,len=ts->size-(n->n_value-ts->addr);for(int q=0;q<o->ns;q++)if(!strncmp(o->s[q].sectname,"__compact_unwind",16))for(u32 z=0;z+32<=o->s[q].size;z+=32){u64 a=*(u64*)(o->o+o->s[q].offset+z);if(a==n->n_value){len=*(u32*)(o->o+o->s[q].offset+z+8);enc=*(u32*)(o->o+o->s[q].offset+z+12);}}
     u8 b[160]={0};u8*w=b;*(u32*)w=16;w+=4;*(u32*)w=0;w+=4;*w++=1;*w++='z';*w++='R';*w++=0;*w++=1;*w++=0x78;*w++=30;*w++=1;*w++=0x10;*w++=0x0c;*w++=31;*w++=0;
     u8*F=w;w+=4;*(u32*)w=(u32)(w-b);w+=4;u64 va=(e+(w-b))-segs[1]->fileoff+segs[1]->vmaddr;*(u64*)w=o->at[n->n_sect-1]+n->n_value-ts->addr-va;w+=8;*(u64*)w=len;w+=8;*w++=0;
     if((enc&0x0f000000)==0x04000000){*w++=0x0c;*w++=29;*w++=16;*w++=0x80|30;*w++=1;*w++=0x80|29;*w++=2;int sl=3;for(int q=0;q<5;q++)if(enc&(1<<q)){*w++=0x80|(19+2*q);*w++=sl++;*w++=0x80|(20+2*q);*w++=sl++;}for(int q=0;q<4;q++)if(enc&(0x100<<q)){*w++=0x05;*w++=72+2*q;*w++=sl++;*w++=0x05;*w++=73+2*q;*w++=sl++;}}
     else if((enc&0x0f000000)==0x02000000){if(enc&0xfff)DIE("a frameless row that saves");*w++=0x0e;uleb(&w,((enc>>12)&0xfff)*16);}
     else if(enc)DIE("compact row %x",enc);
     while((w-F)%8!=4)*w++=0;*(u32*)F=(u32)(w-F-4);size_t z=w-b;if(e+z+8>R.ehEnd)DIE("unwind slack spent");put(e,b,z);e+=z;}}
 \}}s or die;
s{static u64 symaddr}{static u32 nsymsof(Obj*o){return ((struct symtab_command*)cmdof(o->o,LC_SYMTAB))->nsyms;}\nstatic u64 symaddr};
print;

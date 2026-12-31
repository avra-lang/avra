#include <stdio.h>
#include <stdint.h>
int main(){int64_t t[6],k[4]={0};FILE*f=fopen("dump.bin","rb");while(fread(t,48,1,f)==1)k[t[2]&3]++;printf("in %lld own %lld named %lld\n",k[0],k[1],k[2]);}

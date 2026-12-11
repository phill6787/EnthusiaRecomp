#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
static uint64_t rd64(const uint8_t*p){uint64_t v;memcpy(&v,p,8);return v;}
// returns bytes consumed for one tag at p, or 0 if implausible
static uint64_t tagLen(const uint8_t*p,uint64_t left,uint32_t*info){
    uint64_t lo=rd64(p),hi=rd64(p+8);
    uint32_t nloop=lo&0x7FFF,eop=(lo>>15)&1,flg=(lo>>58)&3;
    uint32_t nreg=(lo>>60)&0xF; if(!nreg)nreg=16;
    uint32_t prim=(lo>>47)&0x7FF;
    if(nloop==0||nloop>4096) return 0;
    if(flg==0||flg==1){ if((uint64_t)nloop*nreg*16+16>left) return 0; }
    else if(flg==2){ if((uint64_t)nloop*16+16>left) return 0; }
    else { if((uint64_t)nloop*32+16>left) return 0; }
    uint64_t len=16;
    if(flg==0) len+=(uint64_t)nloop*nreg*16;
    else if(flg==1) len+=(uint64_t)nloop*8 + (uint64_t)nloop*nreg*16; // reglist table + data (approx: reglist nloop*8B)
    else if(flg==2) len+=(uint64_t)nloop*16;
    else len+=(uint64_t)nloop*32;
    if(len>left) return 0;
    info[0]=nloop;info[1]=eop;info[2]=flg;info[3]=nreg;info[4]=prim;
    for(int i=0;i<16&&i<(int)nreg;i++) info[5+i]=(hi>>(4*i))&0xF;
    return len;
}
int main(int argc,char**argv){
    const char*path=argc>1?argv[1]:"logs/gif/p1_stream.bin";
    long maxoff=argc>2?atol(argv[2]):64*1024*1024;
    FILE*f=fopen(path,"rb"); if(!f){perror("open");return 1;}
    fseek(f,0,SEEK_END); long sz=ftell(f); if(maxoff>0&&maxoff<sz)sz=maxoff; rewind(f);
    uint8_t*d=malloc(sz); fread(d,1,sz,f); fclose(f);
    // try each 16B-aligned start in first 1MB; keep longest chain
    long bestStart=-1,bestLen=0; uint32_t bestInfo[32];
    for(long s=0;s<1024*1024;s+=16){
        uint32_t info[32]; long off=s; int n=0;
        while(off+16<=sz){
            uint64_t l=tagLen(d+off,sz-off,info);
            if(!l)break;
            off+=l;n++;
            if(n>100000)break;
        }
        if(off-s>bestLen){bestLen=off-s;bestStart=s;memcpy(bestInfo,info,sizeof(info));}
        if(n>2000)break; // good enough
    }
    printf("best start=0x%lx chainBytes=%ld\n",bestStart,bestLen);
    // print first 40 tags of best chain
    long off=bestStart;int n=0;
    static const char*RN[16]={"PRIM","RGBAQ","ST","UV","XYZF2","XYZF3","TEX0_1","TEX0_2","TEX1_1","TEX1_2","CLAMP_1","CLAMP_2","FOG","R13","R14","R15"};
    while(off+16<=sz&&n<40){
        uint32_t info[32];uint64_t l=tagLen(d+off,sz-off,info);
        if(!l){printf("  desync at 0x%lx\n",off);break;}
        printf("tag%02d +0x%06lx nloop=%-5u eop=%u flg=%u nreg=%-2u prim=%-4u regs=",
            n,off,info[0],info[1],info[2],info[3],info[4]);
        for(uint32_t i=0;i<info[3]&&i<10;i++)printf("%s ",RN[info[5+i]]);
        printf(" len=%lu\n",(unsigned long)l);
        off+=l;n++;
    }
    return 0;
}

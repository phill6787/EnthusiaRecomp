#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
int main(int argc,char**argv){
    const char*in=argc>1?argv[1]:"logs/gif/gif_stream.bin";
    const char*out=argc>2?argv[2]:"logs/gif/p1_stream.bin";
    const char*idx=argc>3?argv[3]:"logs/gif/p1_index.txt";
    FILE*f=fopen(in,"rb"); if(!f){perror("in");return 1;}
    FILE*o=fopen(out,"wb"); FILE*i=fopen(idx,"w");
    if(!o||!i){perror("out");return 1;}
    uint64_t rec=0,p1=0; long outpos=0;
    uint8_t buf[1<<20];
    while(1){
        uint32_t tag[2];
        if(fread(tag,4,2,f)!=2)break;
        uint32_t p=tag[0],s=tag[1];
        if(p<1||p>3||s==0||s>0x4000000)break;
        rec++;
        if(p==1){
            fprintf(i,"%llu %u\n",(unsigned long long)p1,s);
            uint32_t left=s;
            while(left){uint32_t c=left>sizeof(buf)?sizeof(buf):left; if(fread(buf,1,c,f)!=c)return 2; fwrite(buf,1,c,o); left-=c;}
            outpos+=s; p1++;
        } else fseek(f,s,SEEK_CUR);
    }
    fprintf(stderr,"p1 records=%llu bytes=%ld\n",(unsigned long long)p1,outpos);
    fclose(f);fclose(o);fclose(i);return 0;
}

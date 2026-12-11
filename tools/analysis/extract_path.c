#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
int main(int argc,char**argv){
    int want=argc>1?atoi(argv[1]):2;
    const char*in=argc>2?argv[2]:"logs/gif/gif_stream.bin";
    const char*out=argc>3?argv[3]:"logs/gif/pX_stream.bin";
    const char*idx=argc>4?argv[4]:"logs/gif/pX_index.txt";
    FILE*f=fopen(in,"rb"); if(!f){perror("in");return 1;}
    FILE*o=fopen(out,"wb"); FILE*i=fopen(idx,"w");
    if(!o||!i){perror("out");return 1;}
    uint64_t rec=0,n=0; long outpos=0;
    uint8_t buf[1<<20];
    while(1){
        uint32_t tag[2];
        if(fread(tag,4,2,f)!=2)break;
        uint32_t p=tag[0],s=tag[1];
        if(p<1||p>3||s==0||s>0x4000000)break;
        rec++;
        if((int)p==want){
            fprintf(i,"%llu %u\n",(unsigned long long)n,s);
            uint32_t left=s;
            while(left){uint32_t c=left>sizeof(buf)?sizeof(buf):left; if(fread(buf,1,c,f)!=c)return 2; fwrite(buf,1,c,o); left-=c;}
            outpos+=s; n++;
        } else fseek(f,s,SEEK_CUR);
    }
    fprintf(stderr,"path%d records=%llu bytes=%ld\n",want,(unsigned long long)n,outpos);
    fclose(f);fclose(o);fclose(i);return 0;
}

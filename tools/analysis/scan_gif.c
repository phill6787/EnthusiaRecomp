#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
int main(int argc,char**argv){
    const char*path=argc>1?argv[1]:"logs/gif/gif_stream.bin";
    FILE*f=fopen(path,"rb"); if(!f){perror("open");return 1;}
    fseek(f,0,SEEK_END); long sz=ftell(f); rewind(f);
    fprintf(stderr,"size=%ld\n",sz);
    uint64_t rec=0,p1=0,p2=0,p3=0,other=0;
    uint64_t p1bytes=0; long firstP1=-1;
    // histogram of path1 sizes
    uint64_t h[64]={0};
    while(1){
        uint32_t tag[2];
        if(fread(tag,4,2,f)!=2)break;
        uint32_t p=tag[0],s=tag[1];
        if(p<1||p>3||s==0||s>0x4000000){fprintf(stderr,"desync at rec %llu off~%ld p=%u s=%u\n",(unsigned long long)rec,ftell(f)-8,p,s);break;}
        rec++;
        if(p==1){p1++;p1bytes+=s;if(firstP1<0)firstP1=ftell(f)-8;if(s<64)h[s]++;else h[63]++;}
        else if(p==2)p2++;else p3++;
        fseek(f,s,SEEK_CUR);
    }
    printf("records=%llu p1=%llu p1bytes=%llu p2=%llu p3=%llu firstP1off=%ld\n",
        (unsigned long long)rec,(unsigned long long)p1,(unsigned long long)p1bytes,
        (unsigned long long)p2,(unsigned long long)p3,firstP1);
    printf("p1 size hist (<64 exact, else bucket63):\n");
    for(int i=0;i<64;i++)if(h[i])printf("  %d: %llu\n",i,(unsigned long long)h[i]);
    fclose(f);return 0;
}

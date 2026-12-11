import struct, sys
sys.path.insert(0,'tools/analysis')
from p2tris import parse_record, tris_for

def main():
    idx=[tuple(map(int,l.split())) for l in open('logs/gif/p2_index.txt')]
    data=open('logs/gif/p2_stream.bin','rb').read()
    offs=[];o=0
    for k,s in idx: offs.append(o); o+=s
    start=int(sys.argv[1]); count=int(sys.argv[2]); out=sys.argv[3]
    with open(out,'w') as f:
        nv=0; nt=0
        for i in range(start,min(start+count,len(idx))):
            k,s=idx[i]; rec=data[offs[i]:offs[i]+s]
            for prim,verts in parse_record(rec):
                t=prim&7
                base=nv
                for v in verts:
                    f.write('v %.4f %.4f %.4f %.3f %.3f %.3f\n'%(v[0],v[1],v[2],v[3]/255,v[4]/255,v[5]/255))
                    nv+=1
                if t==3:
                    for j in range(0,len(verts)-2,3):
                        f.write('f %d %d %d\n'%(base+j+1,base+j+2,base+j+3)); nt+=1
                elif t==4:
                    for j in range(len(verts)-2):
                        a,b,c=base+j+1,base+j+2,base+j+3
                        f.write('f %d %d %d\n'%(a,b,c) if j%2==0 else 'f %d %d %d\n'%(b,a,c)); nt+=1
                elif t==5:
                    for j in range(1,len(verts)-1):
                        f.write('f %d %d %d\n'%(base+1,base+j+1,base+j+2)); nt+=1
        print('wrote',out,'verts',nv,'tris',nt)
main()

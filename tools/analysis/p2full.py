import struct, sys
sys.path.insert(0,'tools/analysis')
from p2tris import parse_record

def main():
    idx=[tuple(map(int,l.split())) for l in open('logs/gif/p2_index.txt')]
    data=open('logs/gif/p2_stream.bin','rb').read()
    offs=[];o=0
    for k,s in idx: offs.append(o); o+=s
    out=sys.argv[1] if len(sys.argv)>1 else 'logs/gif/p2_full.obj'
    nv=0; nt=0; zs=[]
    recs_with_tris=0
    with open(out,'w') as f:
        for i in range(len(idx)):
            k,s=idx[i]; rec=data[offs[i]:offs[i]+s]
            groups=parse_record(rec)
            had=False
            for prim,verts in groups:
                t=prim&7
                if t not in (3,4,5) or len(verts)<3: 
                    # still count verts? only emit tri-capable groups to keep OBJ clean
                    continue
                had=True
                base=nv
                for v in verts:
                    f.write('v %.4f %.4f %.4f %.3f %.3f %.3f\n'%(v[0],v[1],v[2],v[3]/255,v[4]/255,v[5]/255))
                    zs.append(v[2]); nv+=1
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
            if had: recs_with_tris+=1
    print('wrote',out)
    print('records',len(idx),'records_with_tris',recs_with_tris)
    print('verts',nv,'tris',nt)
    if not zs:
        print('NO VERTS'); return
    zmin,zmax=min(zs),max(zs)
    print('Z min %.4f max %.4f'%(zmin,zmax))
    # histogram: 40 buckets
    B=40
    h=[0]*B
    for z in zs:
        b=int((z-zmin)/(zmax-zmin+1e-9)*(B-1))
        h[max(0,min(B-1,b))]+=1
    print('Z histogram (%d buckets, %.4f..%.4f):'%(B,zmin,zmax))
    mx=max(h) or 1
    for i,c in enumerate(h):
        lo=zmin+(zmax-zmin)*i/B; hi=zmin+(zmax-zmin)*(i+1)/B
        print('  %8.3f..%8.3f %8d %s'%(lo,hi,c,'#'*(c*60//mx)))
main()

import struct, sys

VGS='game/ENTHUSIA/output/map/vgs/099_00/mesh.vgs'
MAP='game/ENTHUSIA/output/pack/mappk/099_00.map'

def load_vgs(path):
    d=open(path,'rb').read()
    ents=[]
    for i in range((len(d)-8)//8):
        a,b=struct.unpack_from('<II',d,8+i*8)
        if a==0xffffffff or a>0x100000 or b>0x400000: break
        ents.append((a,b))
    return ents

def score_vert(x,y,z):
    if not all(v==v and -1e6<v<1e6 for v in (x,y,z)): return 0
    # plausible world coords: not all zero, not denormal, reasonable magnitude
    if abs(x)<1e-20 and abs(y)<1e-20 and abs(z)<1e-20: return 0
    return 1

def try_stride(m, ents, stride, vlayout):
    """vlayout: 'xyz_uv_rgba_pad' etc — return per-entry stats"""
    results=[]
    for idx,(cnt,off) in enumerate(ents):
        n=min(cnt,200)  # sample up to 200 verts for speed
        good=0; zs=[]
        for k in range(n):
            o=off+k*stride
            if o+12>len(m): break
            if vlayout=='xyz_first':
                x,y,z=struct.unpack_from('<fff',m,o)
            elif vlayout=='uv_first':
                u,vv,x,y,z=struct.unpack_from('<fff',m,o)  # unlikely
            good+=score_vert(x,y,z)
            zs.append(z)
        results.append((idx,cnt,off,good,n,zs))
    return results

def main():
    ents=load_vgs(VGS)
    m=open(MAP,'rb').read()
    print('vgs entries',len(ents),'map size',hex(len(m)))
    for stride in [32,48,24,16,12,64,40]:
        res=try_stride(m,ents,stride,'xyz_first')
        fully=sum(1 for r in res if r[3]==r[4] and r[4]>0)
        partial=sum(1 for r in res if 0<r[3]<r[4])
        print('stride %2d: fully-good %3d  partial %3d  dead %3d'%(stride,fully,partial,len(res)-fully-partial))

if __name__=='__main__':
    main()

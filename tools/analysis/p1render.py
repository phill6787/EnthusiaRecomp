import struct, sys

# Per-record GIF parser. Formats per Crash ee/gif.cpp + gs.h StripVertex:
#   XYZ2 (0x05): x=q0&0xFFFF, y=q1&0xFFFF, z=q2(u32); ADC=(q3>>15)&1 (0=queue only)
#   XYZF2(0x04): x=q0&0xFFFF, y=q1&0xFFFF, z=(q2>>4)&0xFFFFFF(sext24), f=(q3>>4)&0xFF
#   XYZ3 (0x0D)/XYZF3(0x0C): same fields, ADC bit semantics
#   RGBAQ(0x01): r=q0&0xFF g=q1&0xFF b=q2&0xFF a=q3&0xFF ; Q=f32 from ST.q2
#   ST   (0x02): S=q0 T=q1 (u32), Q=f32(q2)
#   UV   (0x03): u=q0&0x3FFF v=q1&0x3FFF
#   PRIM (0x00): prim value

def s16(v): return v-0x10000 if v&0x8000 else v
def sext(v,b): 
    m=1<<(b-1); return (v^m)-m

def parse_record(d):
    off=0; out=[]; prim_cur=0
    while off+16<=len(d):
        lo,hi=struct.unpack_from('<QQ',d,off); off+=16
        nloop=lo&0x7FFF; eop=(lo>>15)&1; pre=(lo>>46)&1
        prim=(lo>>47)&0x7FF; flg=(lo>>58)&3; nreg=(lo>>60)&0xF or 16
        regs=[(hi>>(4*i))&0xF for i in range(min(nreg,16))]
        if pre and flg==0: prim_cur=prim
        if nloop==0:
            if eop: break
            continue
        if flg==0:
            for loop in range(nloop):
                cols={}
                for r in range(nreg):
                    if off+16>len(d): return out
                    rg=regs[r] if r<len(regs) else 0
                    cols[rg]=struct.unpack_from('<4I',d,off); off+=16
                    if rg==0: prim_cur=cols[0][0]&0x7FF
                v=decode(cols)
                if v: out.append((prim_cur,v))
        elif flg==1:
            for loop in range(nloop):
                cols={}
                for r in range(nreg):
                    if off+16>len(d): return out
                    val,addr=struct.unpack_from('<QQ',d,off); off+=16
                    a=addr&0xFF
                    cols[a]=(val&0xFFFFFFFF,(val>>32)&0xFFFFFFFF,(val>>32)&0xFFFFFFFF,0)
                    if a==0: prim_cur=cols[0][0]&0x7FF
                v=decode(cols)
                if v: out.append((prim_cur,v))
        else:
            off+= nloop*(16 if flg==2 else 32)
        if eop: break
    return out

def decode(cols):
    x=y=z=None; r=g=b=a=255; q=1.0; s=t=0; u=v=0; adc=1
    for reg,qq in cols.items():
        if reg==2:
            s,t=qq[0],qq[1]
            q=struct.unpack('<f',struct.pack('<I',qq[2]))[0] or 1.0
        elif reg==1:
            r,g,b,a=qq[0]&0xFF,qq[1]&0xFF,qq[2]&0xFF,qq[3]&0xFF
        elif reg==3:
            u,v=qq[0]&0x3FFF,qq[1]&0x3FFF
        elif reg==4:   # XYZF2
            x=sext(qq[0]&0xFFFF,16); y=sext(qq[1]&0xFFFF,16)
            z=sext((qq[2]>>4)&0xFFFFFF,24); adc=1
        elif reg==5:   # XYZ2
            x=sext(qq[0]&0xFFFF,16); y=sext(qq[1]&0xFFFF,16)
            z=sext(qq[2],32); adc=(qq[3]>>15)&1
        elif reg==0x0C: # XYZF3
            x=sext(qq[0]&0xFFFF,16); y=sext(qq[1]&0xFFFF,16)
            z=sext((qq[2]>>4)&0xFFFFFF,24); adc=(qq[3]>>15)&1
        elif reg==0x0D: # XYZ3
            x=sext(qq[0]&0xFFFF,16); y=sext(qq[1]&0xFFFF,16)
            z=sext(qq[2],32); adc=(qq[3]>>15)&1
    if x is None or not adc: return None
    return (x,y,z,r,g,b,a,u,v,q)

def main():
    idx=[tuple(map(int,l.split())) for l in open('logs/gif/p1_index.txt')]
    data=open('logs/gif/p1_stream.bin','rb').read()
    offs=[];o=0
    for k,s in idx: offs.append(o); o+=s
    start=int(sys.argv[1]) if len(sys.argv)>1 else 200000
    count=int(sys.argv[2]) if len(sys.argv)>2 else 300
    verts=[]; hist={}
    for i in range(start,min(start+count,len(idx))):
        k,s=idx[i]; rec=data[offs[i]:offs[i]+s]
        for prim,v in parse_record(rec):
            hist[(prim&7,(prim>>3)&1)]=hist.get((prim&7,(prim>>3)&1),0)+1
            verts.append(v)
    print('verts',len(verts),'prims',hist)
    if not verts: return
    xs=[v[0] for v in verts]; ys=[v[1] for v in verts]; zs=[v[2] for v in verts]
    print('X %d..%d Y %d..%d Z %d..%d'%(min(xs),max(xs),min(ys),max(ys),min(zs),max(zs)))
    # ASCII scatter X,Y and X,Z
    for plane,(ai,bi,name) in {'XY':(0,1,'X-Y'),'XZ':(0,2,'X-Z'),'YZ':(1,2,'Y-Z')}.items():
        A=[v[ai] for v in verts]; B=[v[bi] for v in verts]
        mnA,mxA,mnB,mxB=min(A),max(A),min(B),max(B)
        W,Hh=70,20
        grid=[[' ']*W for _ in range(Hh)]
        for va,vb in zip(A,B):
            cx=int((va-mnA)/max(1,mxA-mnA)*(W-1)); cy=int((vb-mnB)/max(1,mxB-mnB)*(Hh-1))
            if 0<=cx<W and 0<=cy<Hh: grid[Hh-1-cy][cx]='#'
        print('--- %s (%d..%d x %d..%d) ---'%(name,mnA,mxA,mnB,mxB))
        for r in grid: print(''.join(r))
main()

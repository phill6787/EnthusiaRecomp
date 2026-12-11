import struct, sys

def sext(v,b):
    m=1<<(b-1); return (v^m)-m

def parse_record(d):
    """per-record GIF tag walk; returns list of (prim, vertex dict)"""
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
        if flg==0:  # PACKED
            for loop in range(nloop):
                cols={}
                for r in range(nreg):
                    if off+16>len(d): return out
                    rg=regs[r] if r<len(regs) else 0
                    cols[rg]=struct.unpack_from('<4I',d,off); off+=16
                    if rg==0: prim_cur=cols[0][0]&0x7FF
                v=decode(cols)
                if v: out.append((prim_cur,v))
        elif flg==1:  # REGLIST: qword = two u64 values; reg cycles regs[0..nreg-1]
            # data size = ceil(nloop*nreg/2) qwords
            nq=(nloop*nreg+1)//2
            reg_i=0; remaining=nloop*nreg
            for q in range(nq):
                if off+16>len(d): return out
                v0,v1=struct.unpack_from('<QQ',d,off); off+=16
                for half in (v0,v1):
                    if remaining<=0: break
                    rg=regs[reg_i] if reg_i<len(regs) else 0
                    # reg write value = u64 -> interpret per reg
                    cols={rg:(half&0xFFFFFFFF,(half>>32)&0xFFFFFFFF,(half>>32)&0xFFFFFFFF,(half>>32)&0xFFFFFFFF)}
                    # note: for XYZ2 frontend wants lo=u64 first8, hi=next8 -- reglist gives only u64!
                    reg_i+=1; remaining-=1
                    if reg_i>=nreg: reg_i=0
            # reglist vertex decode needs u64->fields; approximate: skip (rare)
        elif flg==2:
            off+=nloop*16
        else:
            off+=nloop*32
        if eop: break
    return out

def decode(cols):
    # cols: reg -> (q0,q1,q2,q3) as in PACKED 16B layout (4xu32)
    # XYZ2(reg5)/XYZF2(4)/XYZF3(0xC)/XYZ3(0xD): use frontend packed decode
    # lo = q0|q1<<32 ; hi = q2|q3<<32
    x=y=z=None; r=g=b=a=255; u=v=0
    for reg,qq in cols.items():
        lo=qq[0]|(qq[1]<<32); hi=qq[2]|(qq[3]<<32)
        if reg==1:  # RGBAQ: r=lo&FF g=(lo>>32)&FF b=hi&FF a=(hi>>32)&FF
            r=lo&0xFF; g=(lo>>32)&0xFF; b=hi&0xFF; a=(hi>>32)&0xFF
        elif reg==2: pass
        elif reg==3: u=lo&0x3FFF; v=(lo>>32)&0x3FFF
        elif reg==5:  # XYZ2
            x=sext(lo&0xFFFF,16); y=sext((lo>>32)&0xFFFF,16); z=hi&0xFFFFFFFF
        elif reg==4:  # XYZF2
            x=sext(lo&0xFFFF,16); y=sext((lo>>32)&0xFFFF,16); z=sext((hi>>4)&0xFFFFFF,24)
        elif reg==0x0C:
            x=sext(lo&0xFFFF,16); y=sext((lo>>32)&0xFFFF,16); z=hi&0xFFFFFFFF
        elif reg==0x0D:
            x=sext(lo&0xFFFF,16); y=sext((lo>>32)&0xFFFF,16); z=hi&0xFFFFFFFF
    if x is None: return None
    return (x,y,z,r,g,b,a,u,v)

def main():
    which=sys.argv[3] if len(sys.argv)>3 else 'p2'
    idx=[tuple(map(int,l.split())) for l in open('logs/gif/%s_index.txt'%which)]
    data=open('logs/gif/%s_stream.bin'%which,'rb').read()
    offs=[];o=0
    for k,s in idx: offs.append(o); o+=s
    start=int(sys.argv[1]); count=int(sys.argv[2])
    verts=[]; hist={}
    for i in range(start,min(start+count,len(idx))):
        k,s=idx[i]; rec=data[offs[i]:offs[i]+s]
        for prim,v in parse_record(rec):
            hist[(prim&7,(prim>>3)&1)]=hist.get((prim&7,(prim>>3)&1),0)+1
            verts.append(v)
    print(which,'rec',start,'verts',len(verts),'prims',hist)
    if not verts: return
    xs=[v[0] for v in verts]; ys=[v[1] for v in verts]; zs=[v[2] for v in verts]
    print('X %d..%d Y %d..%d Z %d..%d'%(min(xs),max(xs),min(ys),max(ys),min(zs),max(zs)))
    for ai,bi,name in [(0,1,'X-Y'),(0,2,'X-Z'),(1,2,'Y-Z')]:
        A=[v[ai] for v in verts]; B=[v[bi] for v in verts]
        mnA,mxA,mnB,mxB=min(A),max(A),min(B),max(B)
        W,Hh=70,20; grid=[[' ']*W for _ in range(Hh)]
        for va,vb in zip(A,B):
            cx=int((va-mnA)/max(1,mxA-mnA)*(W-1)); cy=int((vb-mnB)/max(1,mxB-mnB)*(Hh-1))
            if 0<=cx<W and 0<=cy<Hh: grid[Hh-1-cy][cx]='#'
        print('--- %s ---'%name)
        for r in grid: print(''.join(r))
main()

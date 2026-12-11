import struct, sys

def sext(v,b):
    m=1<<(b-1); return (v^m)-m

def parse_record(d):
    """returns list of (prim_u32, [verts]) grouped per tag"""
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
        if flg!=0:
            if flg==1: off+=(nloop*nreg+1)//2*16
            elif flg==2: off+=nloop*16
            else: off+=nloop*32
            if eop: break
            continue
        # PACKED: collect per-vertex cols then emit on XYZ reg
        verts=[]
        for loop in range(nloop):
            cols={}
            for r in range(nreg):
                if off+16>len(d): return out
                rg=regs[r] if r<len(regs) else 0
                cols[rg]=struct.unpack_from('<4I',d,off); off+=16
                if rg==0: prim_cur=cols[0][0]&0x7FF
            v=mkvert(cols)
            if v: verts.append(v)
        if verts: out.append((prim_cur,verts))
        if eop: break
    return out

def mkvert(cols):
    x=y=z=None; r=g=b=a=255; u=v=0; adc=1
    for reg,qq in cols.items():
        lo=qq[0]|(qq[1]<<32); hi=qq[2]|(qq[3]<<32)
        if reg==1: r,g,b,a=lo&0xFF,(lo>>32)&0xFF,hi&0xFF,(hi>>32)&0xFF
        elif reg==3: u=(lo&0x3FFF)/64.0; v=((lo>>32)&0x3FFF)/64.0
        elif reg==5:
            x=(lo&0xFFFF)/16.0; y=((lo>>32)&0xFFFF)/16.0
            z=(hi&0xFFFFFFFF)/65536.0
            adc=0 if ((hi>>47)&1) else 1
        elif reg==4:
            x=(lo&0xFFFF)/16.0; y=((lo>>32)&0xFFFF)/16.0
            z=((hi>>4)&0xFFFFFF)/65536.0; adc=1
        elif reg in (0x0C,0x0D):
            x=(lo&0xFFFF)/16.0; y=((lo>>32)&0xFFFF)/16.0
            z=(hi&0xFFFFFFFF)/65536.0; adc=0 if ((hi>>47)&1) else 1
    if x is None or not adc: return None
    return (x,y,z,r,g,b,a,u,v)

def tris_for(prim,verts):
    t=prim&7
    if t==3:  # triangle
        for i in range(0,len(verts)-2,3): yield verts[i],verts[i+1],verts[i+2]
    elif t==4:  # strip
        for i in range(len(verts)-2):
            a,b,c=verts[i],verts[i+1],verts[i+2]
            yield (a,b,c) if i%2==0 else (b,a,c)
    elif t==5:  # fan
        for i in range(1,len(verts)-1): yield verts[0],verts[i],verts[i+1]
    elif t==6:  # sprite -> 2 tris
        if len(verts)>=2:
            a,b=verts[0],verts[1]
            # sprite is a quad via reg write pairs; approximate: skip
    return

def main():
    which='p2'
    idx=[tuple(map(int,l.split())) for l in open('logs/gif/%s_index.txt'%which)]
    data=open('logs/gif/%s_stream.bin'%which,'rb').read()
    offs=[];o=0
    for k,s in idx: offs.append(o); o+=s
    start=int(sys.argv[1]); count=int(sys.argv[2])
    allv=[]; alltri=[]
    for i in range(start,min(start+count,len(idx))):
        k,s=idx[i]; rec=data[offs[i]:offs[i]+s]
        for prim,verts in parse_record(rec):
            if (prim&7) in (3,4,5):
                for t in tris_for(prim,verts): alltri.append(t)
            allv+=verts
    print('verts',len(allv),'tris',len(alltri))
    if not allv: return
    xs=[v[0] for v in allv]; ys=[v[1] for v in allv]
    print('X %.1f..%.1f Y %.1f..%.1f'%(min(xs),max(xs),min(ys),max(ys)))
    # rasterize tri edges to ASCII
    W,Hh=100,30
    grid=[[' ']*W for _ in range(Hh)]
    def px(x,y):
        if min(xs)==max(xs) or min(ys)==max(ys): return None
        cx=int((x-min(xs))/(max(xs)-min(xs))*(W-1)); cy=int((y-min(ys))/(max(ys)-min(ys))*(Hh-1))
        return (cx,Hh-1-cy) if 0<=cx<W and 0<=cy<Hh else None
    def plot(p):
        if p and 0<=p[0]<W and 0<=p[1]<Hh: grid[p[1]][p[0]]='#'
    def line(pa,pb):
        steps=max(abs(pb[0]-pa[0]),abs(pb[1]-pa[1]),1)
        for t in range(steps+1):
            plot((int(pa[0]+(pb[0]-pa[0])*t/steps),int(pa[1]+(pb[1]-pa[1])*t/steps)))
    for a,b,c in alltri[:200000]:
        pa,pb,pc=px(a[0],a[1]),px(b[0],b[1]),px(c[0],c[1])
        if pa and pb and pc:
            line(pa,pb);line(pb,pc);line(pc,pa)
        elif pa: plot(pa)
    for r in grid: print(''.join(r))
main()

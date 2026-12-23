import struct, zlib, sys
def read(path):
    b=open(path,'rb').read()
    size,magic,nf,w,h,depth=struct.unpack_from('<IHHHHH',b,0)
    assert magic==0xA5E0
    pos=128; layers=[]; frames=[]; tags=[]; other=set()
    for fi in range(nf):
        fsize,fm,oldn,dur,_,newn=struct.unpack_from('<IHHH2sI',b,pos)
        n=newn or oldn; p=pos+16; cels={}
        for ci in range(n):
            cs,ct=struct.unpack_from('<IH',b,p); d=b[p+6:p+cs]
            if ct==0x2004:
                flags,lt,lvl=struct.unpack_from('<HHH',d,0); nl=struct.unpack_from('<H',d,16)[0]
                layers.append(dict(name=d[18:18+nl].decode(),flags=flags,type=lt,level=lvl))
            elif ct==0x2005:
                li,x,y,op,t=struct.unpack_from('<HhhBH',d,0)
                if t==2:
                    cw,chh=struct.unpack_from('<HH',d,16); cels[li]=dict(x=x,y=y,w=cw,h=chh,data=zlib.decompress(d[20:]))
                elif t==0:
                    cw,chh=struct.unpack_from('<HH',d,16); cels[li]=dict(x=x,y=y,w=cw,h=chh,data=d[20:20+cw*chh*4])
                elif t==1:
                    src=struct.unpack_from('<H',d,16)[0]; cels[li]=frames[src]['cels'].get(li)
            elif ct==0x2018:
                nt=struct.unpack_from('<H',d,0)[0]; q=10
                for k in range(nt):
                    a,bb=struct.unpack_from('<HH',d,q); q+=17; ln=struct.unpack_from('<H',d,q)[0]; q+=2
                    tags.append(dict(name=d[q:q+ln].decode(),a=a,b=bb)); q+=ln
            else: other.add(hex(ct))
            p+=cs
        frames.append(dict(dur=dur,cels={k:v for k,v in cels.items() if v}))
        pos+=fsize
    return dict(w=w,h=h,depth=depth,layers=layers,frames=frames,tags=tags,other=other)
if __name__=='__main__':
    a=read(sys.argv[1]); print(a['w'],a['h'],a['depth'],len(a['frames']),[l['name'] for l in a['layers']]); print([ (t['name'],t['a'],t['b']) for t in a['tags']]); print(a['other'])

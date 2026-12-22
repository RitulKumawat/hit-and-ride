#!/usr/bin/env python3
"""shrink_glb.py in.glb out.glb [largest picture side]
Makes a downloaded model small enough for traffic: pictures shrunk and stored as JPEG, bump maps left out."""
import io,json,struct,sys
from PIL import Image
def shrink(src,dst,most=1024):
    b=open(src,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; g=json.loads(b[20:20+n]); bin_=b[20+n+8:]
    for m in g.get('materials',[]): m.pop('normalTexture',None); m.pop('occlusionTexture',None)
    used=set()
    for m in g.get('materials',[]):
        for t in [m.get('emissiveTexture')]+[m.get('pbrMetallicRoughness',{}).get(k) for k in ('baseColorTexture','metallicRoughnessTexture')]:
            if t: used.add(g['textures'][t['index']]['source'])
    out=bytearray(); img={im['bufferView']:i for i,im in enumerate(g.get('images',[])) if 'bufferView' in im}
    for i,v in enumerate(g['bufferViews']):
        d=bin_[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
        if i in img:
            k=img[i]
            if k in used:
                p=Image.open(io.BytesIO(d)); s=min(1,most/max(p.size)); p=p.resize((max(1,int(p.width*s)),max(1,int(p.height*s))),Image.LANCZOS); f=io.BytesIO()
                if p.mode in ('RGBA','LA') and p.getextrema()[-1][0]<250: p.convert('RGBA').save(f,'PNG'); g['images'][k]['mimeType']='image/png'
                else: p.convert('RGB').save(f,'JPEG',quality=90); g['images'][k]['mimeType']='image/jpeg'
                d=f.getvalue()
            else: d=b'\0'*4
        while len(out)%4: out.append(0)
        v['byteOffset']=len(out); v['byteLength']=len(d); v['buffer']=0; out+=d
    while len(out)%4: out.append(0)
    g['buffers']=[{'byteLength':len(out)}]; j=json.dumps(g,separators=(',',':')).encode(); j+=b' '*(-len(j)%4)
    open(dst,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(out))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(out),b'BIN\0')+out)
if __name__=='__main__': shrink(sys.argv[1],sys.argv[2],int(sys.argv[3]) if len(sys.argv)>3 else 1024)

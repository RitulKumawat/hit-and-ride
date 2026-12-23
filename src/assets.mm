#include "assets.h"
#ifdef __APPLE__
#import <Foundation/Foundation.h>
#include <mutex>
#include <sys/stat.h>
#include <unistd.h>
#endif
#include "math.h"
#include <algorithm>
#include <unordered_map>
#define CGLTF_IMPLEMENTATION
#include "../third_party/cgltf.h"
#include "../third_party/stb_image.h"
int Skin::find(const char*n)const{ for(size_t i=0;i<name.size();i++) if(name[i].find(n)!=std::string::npos) return int(i); fprintf(stderr,"no bone %s\n",n); exit(1); }
static uint8_t u8(float x){ return uint8_t(std::min(255.f,std::max(0.f,x*255+.5f))); }
static uint8_t srgb8(float x){ return u8(x<=.0031308f?12.92f*x:1.055f*powf(x,1/2.4f)-.055f); }
Model loadModel(const std::string&path){
    cgltf_options o{}; cgltf_data*d=nullptr; Model m;
    if(cgltf_parse_file(&o,path.c_str(),&d)||cgltf_load_buffers(&o,d,path.c_str())||cgltf_validate(d)){ fprintf(stderr,"cannot read %s\n",path.c_str()); exit(1); }
    std::string dir=path.substr(0,path.rfind('/')+1);
    for(size_t i=0;i<d->images_count;i++){ auto&im=d->images[i]; m.imgFile.push_back(im.uri?dir+im.uri:""); std::vector<uint8_t> b; if(im.buffer_view){ auto p=cgltf_buffer_view_data(im.buffer_view); b.assign(p,p+im.buffer_view->size); } m.imgData.push_back(b); }
    auto img=[&](cgltf_texture_view&t){ return t.texture&&t.texture->image?int(t.texture->image-d->images):-1; };
    for(size_t ni=0;ni<d->nodes_count;ni++){ auto&n=d->nodes[ni]; if(!n.mesh) continue; float w[16]; cgltf_node_transform_world(&n,w); bool sk=n.skin!=nullptr;
        for(size_t pi=0;pi<n.mesh->primitives_count;pi++){ auto&p=n.mesh->primitives[pi]; Part part; part.node=std::string(n.mesh->name?n.mesh->name:"")+"|"+(n.name?n.name:""); auto mt=p.material; 
            float base[4]={1,1,1,1}, met=0, rough=.6f; 
            if(mt){ part.mat=mt->name?mt->name:""; auto&r=mt->pbr_metallic_roughness; memcpy(base,r.base_color_factor,16); met=r.metallic_factor; rough=r.roughness_factor; part.base=img(r.base_color_texture); part.arm=img(r.metallic_roughness_texture); part.nor=img(mt->normal_texture); part.alpha=mt->alpha_mode!=cgltf_alpha_mode_opaque; }
            const cgltf_accessor*P=0,*N=0,*T=0,*J=0,*W=0; for(size_t a=0;a<p.attributes_count;a++){ auto&at=p.attributes[a]; if(at.type==cgltf_attribute_type_position)P=at.data; if(at.type==cgltf_attribute_type_normal)N=at.data; if(at.type==cgltf_attribute_type_texcoord&&at.index==0)T=at.data; if(at.type==cgltf_attribute_type_joints&&at.index==0)J=at.data; if(at.type==cgltf_attribute_type_weights&&at.index==0)W=at.data; }
            if(!P) continue; part.g.v.resize(P->count);
            for(size_t i=0;i<P->count;i++){ Vtx&v=part.g.v[i]; float a[4]={}; cgltf_accessor_read_float(P,i,a,3);
                if(sk) v.p={a[0],a[1],a[2]}; else v.p={w[0]*a[0]+w[4]*a[1]+w[8]*a[2]+w[12],w[1]*a[0]+w[5]*a[1]+w[9]*a[2]+w[13],w[2]*a[0]+w[6]*a[1]+w[10]*a[2]+w[14]};
                float b[4]={0,1,0,0}; if(N) cgltf_accessor_read_float(N,i,b,3); float3 nn= sk? v3(b[0],b[1],b[2]) : v3(w[0]*b[0]+w[4]*b[1]+w[8]*b[2],w[1]*b[0]+w[5]*b[1]+w[9]*b[2],w[2]*b[0]+w[6]*b[1]+w[10]*b[2]); nn=normalize(nn); v.n={nn.x,nn.y,nn.z};
                float t[2]={}; if(T) cgltf_accessor_read_float(T,i,t,2); v.uv={t[0],t[1]}; v.col={srgb8(base[0]),srgb8(base[1]),srgb8(base[2]),u8(base[3])}; v.mr={u8(met),u8(rough),0,0};
                cgltf_uint j[4]={}; float q[4]={1,0,0,0}; if(J) cgltf_accessor_read_uint(J,i,j,4); if(W) cgltf_accessor_read_float(W,i,q,4); v.jn={uint8_t(j[0]),uint8_t(j[1]),uint8_t(j[2]),uint8_t(j[3])}; float s=q[0]+q[1]+q[2]+q[3]; if(s<=0)s=1; v.wt={u8(q[0]/s),u8(q[1]/s),u8(q[2]/s),u8(q[3]/s)}; }
            size_t c=p.indices?p.indices->count:P->count; part.g.i.resize(c); for(size_t i=0;i<c;i++) part.g.i[i]=p.indices?uint32_t(cgltf_accessor_read_index(p.indices,i)):uint32_t(i);
            m.parts.push_back(std::move(part)); } }
    if(d->skins_count){ auto&s=d->skins[0]; for(size_t i=0;i<s.joints_count;i++){ float b[16]; cgltf_accessor_read_float(s.inverse_bind_matrices,i,b,16); float4x4 M; memcpy(&M,b,64); M=simd_inverse(M); m.skin.bind.push_back(M.columns[3].xyz); m.skin.name.push_back(s.joints[i]->name?s.joints[i]->name:""); int par=-1; for(size_t k=0;k<s.joints_count;k++) if(s.joints[k]==s.joints[i]->parent) par=int(k); m.skin.parent.push_back(par); } }
    cgltf_free(d); return m;
}
std::string cacheOf(const std::string&root){
#ifdef __APPLE__
    static std::string d; static std::once_flag once; std::call_once(once,[&]{ d=root+"/assets/cache"; if(root.find(".app/Contents/")!=std::string::npos&&access((d+"/.prepared").c_str(),R_OK)){ d=std::string([NSSearchPathForDirectoriesInDomains(NSCachesDirectory,NSUserDomainMask,YES).firstObject UTF8String])+"/Hit and Ride"; mkdir(d.c_str(),0755); } }); return d;
#else
    return root+"/assets/cache";
#endif
}
#ifdef __APPLE__
static id<MTLTexture> make(id<MTLDevice> d,id<MTLCommandQueue> q,uint8_t*px,int w,int h,bool srgb){
    MTLTextureDescriptor*t=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:srgb?MTLPixelFormatRGBA8Unorm_sRGB:MTLPixelFormatRGBA8Unorm width:w height:h mipmapped:YES]; t.usage=MTLTextureUsageShaderRead; id<MTLTexture> x=[d newTextureWithDescriptor:t];
    [x replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0 withBytes:px bytesPerRow:w*4]; id<MTLCommandBuffer> cb=[q commandBuffer]; id<MTLBlitCommandEncoder> b=[cb blitCommandEncoder]; [b generateMipmapsForTexture:x]; [b optimizeContentsForGPUAccess:x]; [b endEncoding]; [cb commit]; return x;
}
#else
static id<MTLTexture> make(id<MTLDevice> d,id<MTLCommandQueue>,uint8_t*px,int w,int h,bool srgb){ return d->newTexture(srgb?MTLPixelFormatRGBA8Unorm_sRGB:MTLPixelFormatRGBA8Unorm,w,h,px,w*4,0); }
#endif
id<MTLTexture> loadTex(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&f,bool srgb){ int w,h,c; uint8_t*p=stbi_load(f.c_str(),&w,&h,&c,4); if(!p){ fprintf(stderr,"cannot read %s\n",f.c_str()); exit(1);} auto t=make(d,q,p,w,h,srgb); stbi_image_free(p); return t; }
id<MTLTexture> loadPacked(id<MTLDevice> d,id<MTLCommandQueue> q,const std::string&nf,const std::string&af){ int w,h,c,w2,h2; uint8_t*n=stbi_load(nf.c_str(),&w,&h,&c,4),*a=stbi_load(af.c_str(),&w2,&h2,&c,4); if(!n||!a||w!=w2||h!=h2){ fprintf(stderr,"cannot read %s\n",nf.c_str()); exit(1);} for(size_t i=0;i<size_t(w)*h;i++){ n[i*4+2]=a[i*4+1]; n[i*4+3]=a[i*4]; } auto t=make(d,q,n,w,h,false); stbi_image_free(n); stbi_image_free(a); return t; }
id<MTLTexture> modelTex(id<MTLDevice> d,id<MTLCommandQueue> q,const Model&m,int i,bool srgb){ if(i<0) return nil; if(!m.imgFile[i].empty()) return loadTex(d,q,m.imgFile[i],srgb); int w,h,c; uint8_t*p=stbi_load_from_memory(m.imgData[i].data(),int(m.imgData[i].size()),&w,&h,&c,4); if(!p) return nil; auto t=make(d,q,p,w,h,srgb); stbi_image_free(p); return t; }
#ifdef __APPLE__
Mesh upload(id<MTLDevice> d,const Geo&g){ Mesh m; if(g.i.empty()) return m; m.vb=[d newBufferWithBytes:g.v.data() length:g.v.size()*sizeof(Vtx) options:MTLResourceStorageModeShared]; m.ib=[d newBufferWithBytes:g.i.data() length:g.i.size()*4 options:MTLResourceStorageModeShared]; m.count=int(g.i.size()); return m; }
#else
Mesh upload(id<MTLDevice> d,const Geo&g){ Mesh m; if(g.i.empty()) return m; m.vb=d->newBuffer(g.v.data(),g.v.size()*sizeof(Vtx),sizeof(Vtx)); m.ib=d->newBuffer(g.i.data(),g.i.size()*4,4,BufferIndex); m.count=int(g.i.size()); return m; }
#endif
void append(Geo&a,const Geo&b){ uint32_t o=uint32_t(a.v.size()); a.v.insert(a.v.end(),b.v.begin(),b.v.end()); a.i.reserve(a.i.size()+b.i.size()); for(auto i:b.i) a.i.push_back(i+o); }
// Fewer triangles for far-away or repeated things: snap points to a grid and drop what collapses.
Geo decimate(const Geo&g,float cell){ std::unordered_map<uint64_t,uint32_t> m; Geo o; std::vector<uint32_t> r(g.v.size());
    for(size_t i=0;i<g.v.size();i++){ auto&v=g.v[i]; auto k=[&](float x){ return uint64_t(int64_t(floorf(x/cell))+(1<<19))&0xfffff; }; uint64_t key=k(v.p.x)|k(v.p.y)<<20|k(v.p.z)<<40; key^=uint64_t((v.n.x>0)|(v.n.y>0)<<1|(v.n.z>0)<<2)<<61; auto it=m.find(key); if(it==m.end()){ it=m.emplace(key,uint32_t(o.v.size())).first; o.v.push_back(v);} r[i]=it->second; }
    for(size_t i=0;i<g.i.size();i+=3){ uint32_t a=r[g.i[i]],b=r[g.i[i+1]],c=r[g.i[i+2]]; if(a!=b&&b!=c&&a!=c){ o.i.push_back(a);o.i.push_back(b);o.i.push_back(c);} } return o; }

// A leafy thing is many small separate pieces. Keep some of them and make those bigger, so the bush stays as full.
Geo prune(const Geo&g,float keep,float most,float big){
    size_t n=g.v.size(); std::vector<uint32_t> p(n); for(size_t i=0;i<n;i++) p[i]=uint32_t(i); auto f=[&](uint32_t x){ while(p[x]!=x) x=p[x]=p[p[x]]; return x; };
    { std::unordered_map<uint64_t,uint32_t> at; for(size_t i=0;i<n;i++){ auto&v=g.v[i].p; auto k=[](float x){ return uint64_t(int64_t(roundf(x*20000))&0x1fffff); }; uint64_t key=k(v.x)|k(v.y)<<21|k(v.z)<<42; auto it=at.find(key); if(it==at.end()) at[key]=uint32_t(i); else p[f(uint32_t(i))]=f(it->second); } }
    for(size_t i=0;i<g.i.size();i+=3){ p[f(g.i[i+1])]=f(g.i[i]); p[f(g.i[i+2])]=f(g.i[i]); }
    std::vector<float3> c(n,v3(0,0,0)); std::vector<int> m(n,0); std::vector<float> size(n,0); for(size_t i=0;i<n;i++){ uint32_t r=f(uint32_t(i)); c[r]+=v3(g.v[i].p.x,g.v[i].p.y,g.v[i].p.z); m[r]++; } for(size_t i=0;i<n;i++){ uint32_t r=f(uint32_t(i)); size[r]=std::max(size[r],length(v3(g.v[i].p.x,g.v[i].p.y,g.v[i].p.z)-c[r]/float(m[r]))); }
    Geo o; float s=std::min(most,powf(keep,-.46f)); std::vector<int> to(n,-1); for(size_t i=0;i<g.i.size();i+=3){ uint32_t r=f(g.i[i]); if(h01(int(r),17)>keep) continue; for(int k=0;k<3;k++){ uint32_t a=g.i[i+k]; if(to[a]<0){ to[a]=int(o.v.size()); Vtx v=g.v[a]; float3 q=c[r]/float(m[r]), x=q+(v3(v.p.x,v.p.y,v.p.z)-q)*std::clamp(big/std::max(size[r],1e-4f),1.f,s); v.p={x.x,x.y,x.z}; o.v.push_back(v); } o.i.push_back(to[a]); } } return o; }

bool readGeo(const std::string&file,Geo&g){ FILE*f=fopen(file.c_str(),"rb"); if(!f) return false; uint32_t n[3]={}; bool ok=fread(n,4,3,f)==3&&n[0]==sizeof(Vtx); if(ok){ g.v.resize(n[1]); g.i.resize(n[2]); ok=fread(g.v.data(),sizeof(Vtx),n[1],f)==n[1]&&fread(g.i.data(),4,n[2],f)==n[2]; } fclose(f); return ok; }
void writeGeo(const std::string&file,const Geo&g){ FILE*f=fopen((file+".part").c_str(),"wb"); if(!f) return; uint32_t n[3]={uint32_t(sizeof(Vtx)),uint32_t(g.v.size()),uint32_t(g.i.size())}; fwrite(n,4,3,f); fwrite(g.v.data(),sizeof(Vtx),n[1],f); fwrite(g.i.data(),4,n[2],f); fclose(f); rename((file+".part").c_str(),file.c_str()); }

// Conifer needles: every small piece becomes one flat strip of two triangles. The few big pieces (stems) are thinned out normally.
Geo needles(const Geo&g,float keep,float grow){
    size_t n=g.v.size(); std::vector<uint32_t> p(n); for(size_t i=0;i<n;i++) p[i]=uint32_t(i); auto f=[&](uint32_t x){ while(p[x]!=x) x=p[x]=p[p[x]]; return x; }; for(size_t i=0;i<g.i.size();i+=3){ p[f(g.i[i+1])]=f(g.i[i]); p[f(g.i[i+2])]=f(g.i[i]); }
    std::vector<uint32_t> first(n,~0u),next(n,~0u); std::vector<int> cnt(n,0); for(size_t i=n;i-->0;){ uint32_t r=f(uint32_t(i)); next[i]=first[r]; first[r]=uint32_t(i); cnt[r]++; }
    Geo o; auto P=[&](uint32_t i){ return v3(g.v[i].p.x,g.v[i].p.y,g.v[i].p.z); };
    for(size_t r=0;r<n;r++) if(cnt[r]>=4&&h01(int(r),29)<keep){ float3 c=v3(0,0,0); for(uint32_t i=first[r];i!=~0u;i=next[i]) c+=P(i); c/=float(cnt[r]); if(cnt[r]>24) continue; uint32_t far=first[r]; for(uint32_t i=first[r];i!=~0u;i=next[i]) if(length(P(i)-c)>length(P(far)-c)) far=i; float3 ax=normalize(P(far)-c); uint32_t a=far,b=far,d=far,e=far; float ma=-1e9,mb=-1e9,md=1e9,me=1e9;
        for(uint32_t i=first[r];i!=~0u;i=next[i]){ float t=dot(P(i)-c,ax); if(t>ma){ mb=ma; b=a; ma=t; a=i; } else if(t>mb){ mb=t; b=i; } if(t<md){ me=md; e=d; md=t; d=i; } else if(t<me){ me=t; e=i; } }
        float3 root=(P(d)+P(e))/2; uint32_t q=uint32_t(o.v.size()); if(dot(P(a)-P(b),P(d)-P(e))<0) std::swap(d,e); for(uint32_t i:{a,b,d,e}){ Vtx v=g.v[i]; float3 x=root+(P(i)-root)*grow; v.p={x.x,x.y,x.z}; o.v.push_back(v); } for(uint32_t k:{0u,1u,2u,1u,3u,2u}) o.i.push_back(q+k); }
    return o; }

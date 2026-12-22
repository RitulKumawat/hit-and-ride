#include "models.h"
#include "../third_party/meshoptimizer.h"
Geo simplify(const Geo&g,float keep,bool rough){
    if(g.i.empty()) return g; std::vector<uint32_t> rm(g.v.size()); size_t n=meshopt_generateVertexRemap(rm.data(),g.i.data(),g.i.size(),g.v.data(),g.v.size(),sizeof(Vtx)); Geo o; o.v.resize(n); o.i.resize(g.i.size()); meshopt_remapVertexBuffer(o.v.data(),g.v.data(),g.v.size(),sizeof(Vtx),rm.data()); meshopt_remapIndexBuffer(o.i.data(),g.i.data(),g.i.size(),rm.data());
    size_t want=size_t(g.i.size()*keep)/3*3; std::vector<uint32_t> r(o.i.size()); size_t c=rough?meshopt_simplifySloppy(r.data(),o.i.data(),o.i.size(),&o.v[0].p.x,n,sizeof(Vtx),want,1.f,nullptr):meshopt_simplify(r.data(),o.i.data(),o.i.size(),&o.v[0].p.x,n,sizeof(Vtx),want,.05f,0,nullptr); r.resize(c);
    meshopt_optimizeVertexCache(r.data(),r.data(),c,n); std::vector<Vtx> v(n); v.resize(meshopt_optimizeVertexFetch(v.data(),r.data(),c,o.v.data(),n,sizeof(Vtx))); o.v=v; o.i=r; return o;
}
// the same, but with a promise: no point moves further than err metres. bold = seams between colours and hard edges may be crossed as well
Geo slim(const Geo&g,float err,bool bold){
    if(g.i.empty()) return g; std::vector<uint32_t> rm(g.v.size()); size_t n=meshopt_generateVertexRemap(rm.data(),g.i.data(),g.i.size(),g.v.data(),g.v.size(),sizeof(Vtx)); Geo o; o.v.resize(n); o.i.resize(g.i.size()); meshopt_remapVertexBuffer(o.v.data(),g.v.data(),g.v.size(),sizeof(Vtx),rm.data()); meshopt_remapIndexBuffer(o.i.data(),g.i.data(),g.i.size(),rm.data());
    std::vector<uint32_t> r(o.i.size()); size_t c=meshopt_simplify(r.data(),o.i.data(),o.i.size(),&o.v[0].p.x,n,sizeof(Vtx),0,err,meshopt_SimplifyErrorAbsolute|(bold?meshopt_SimplifyPermissive|meshopt_SimplifyPrune:0),nullptr); r.resize(c);
    meshopt_optimizeVertexCache(r.data(),r.data(),c,n); std::vector<Vtx> v(n); v.resize(meshopt_optimizeVertexFetch(v.data(),r.data(),c,o.v.data(),n,sizeof(Vtx))); o.v=v; o.i=r; return o;
}
// the street bike is made of many named pieces: sort them into body, steering, front wheel, rear wheel
void streetBike(const std::string&file,Geo*part){
    Model m=loadModel(file); const float S=.00623f;
    for(auto&p:m.parts){ float3 lo=v3(1e9,1e9,1e9),hi=-lo; for(auto&v:p.g.v){ float3 x=v3(v.p.x,v.p.y,v.p.z); lo=simd_min(lo,x); hi=simd_max(hi,x); } float3 c=(lo+hi)/2; auto is=[&](const char*s){ return p.mat.find(s)!=std::string::npos; }; auto nd=[&](const char*s){ return p.node.find(s)!=std::string::npos; }; if(nd("headlight glass")) continue;
        int k=fabsf(c.y-47.955f)<3&&fabsf(c.z+117.69f)<3?2:fabsf(c.y-49.7f)<2.5f&&fabsf(c.z-117.7f)<2.5f?3:c.z<-62-(160-c.y)*.5f+14?1:0; float3 o=k==2?v3(0,47.955f,-117.69f):k==3?v3(0,49.696f,117.7f):v3(0,0,0);
        bool paint=p.mat=="Paint"; for(auto&v:p.g.v){ v.p={(v.p.x-o.x)*S,(v.p.y-o.y)*S,-(v.p.z-o.z)*S}; v.n.z=-v.n.z; if(paint) v.mr={0,90,255,200}; if(is("Tires")){ v.col={34,33,32,255}; v.mr.y=205; } if(is("Glass")){ v.col={60,60,62,255}; v.mr={0,20,255,0}; } if(is("Seat")) v.mr={0,150,0,0}; if(is("Black_Paint")||is("Wheels")) v.mr.z=120; v.mr.y=std::max<uint8_t>(v.mr.y,30);
            if(nd("tail light")) v.col={210,10,8,255}; if(nd("projector")||nd("LED Lenses")){ v.col={235,226,205,255}; v.mr={0,60,46,255}; } if(nd("tail light LED")||nd("tail light glass")) v.mr={0,60,30,255}; }
        append(part[k],p.g); }
}
void Models::load(id<MTLDevice> dev,id<MTLCommandQueue> q,const std::string&root){
    std::string A=root+"/assets/"; bike=loadBikes(dev,q,root);
    // the rider: thicken the body into a leather suit
    Model m=loadModel(A+"models/rider.glb"); rig.init(m.skin); Geo g; for(auto&p:m.parts) append(g,p.g);
    for(auto&v:g.v){ float ax=fabsf(v.p.x), puff=v.p.y>150?0:ax>72?.75f:ax>20&&v.p.y>120?1.7f:v.p.y<98?.2f+1.4f*sstep(31,36,v.p.y):2.3f; v.p.x+=v.n.x*puff; v.p.y+=v.n.y*puff; v.p.z+=v.n.z*puff; }
    for(auto&v:g.v) v.mr={0,120,0,0}; outfit(g,rig); { std::vector<std::pair<std::string,std::string>> row; for(auto&w:riderList()) row.push_back({w.back,w.number}); letters=lettering(dev,q,root,row); }
    suit[0]=upload(dev,g); suit[1]=upload(dev,simplify(g,.35f)); suit[2]=upload(dev,simplify(g,.08f));
    Model h=loadModel(A+"models/helmet.glb"); Geo k; float3 lo=v3(1e9,1e9,1e9),hi=-lo,gl=v3(0,0,0); int gn=0;
    for(auto&p:h.parts){ bool vis=p.node.find("Glass")!=std::string::npos; for(auto&v:p.g.v){ float3 x=v3(v.p.x,v.p.y,v.p.z); lo=simd_min(lo,x); hi=simd_max(hi,x); if(vis){ gl+=x; gn++; } } append(k,p.g); }
    float3 c=(lo+hi)/2; gl=gl/gn-c; float s=25.2f/(hi.x-lo.x), zf=gl.z<0?-1:1; int hj=rig.head; float3 at=m.skin.bind[hj]+v3(0,8.5f,2.5f);
    for(auto&v:k.v){ v.p={(v.p.x-c.x)*s*zf+at.x,(v.p.y-c.y)*s+at.y,(v.p.z-c.z)*s*zf+at.z}; v.n.x*=zf; v.n.z*=zf; v.mr.z=230; v.jn={uint8_t(hj),0,0,0}; v.wt={255,0,0,0}; }
    id<MTLTexture> hb=modelTex(dev,q,h,h.parts[0].base,true), ha=modelTex(dev,q,h,h.parts[0].arm,false); helmet[0]=upload(dev,simplify(k,.18f)); helmet[1]=upload(dev,simplify(k,.06f,true)); helmet[2]=upload(dev,simplify(k,.01f,true)); for(auto&x:helmet){ x.base=hb; x.arm=ha; }
    printf("rider: %d, %d, %d triangles; helmet %d, %d, %d\n",suit[0].count/3,suit[1].count/3,suit[2].count/3,helmet[0].count/3,helmet[1].count/3,helmet[2].count/3);
}

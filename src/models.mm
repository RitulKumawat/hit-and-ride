#include "models.h"
#include "../third_party/meshoptimizer.h"
Geo simplify(const Geo&g,float keep,bool rough){
    if(g.i.empty()) return g; std::vector<uint32_t> rm(g.v.size()); size_t n=meshopt_generateVertexRemap(rm.data(),g.i.data(),g.i.size(),g.v.data(),g.v.size(),sizeof(Vtx)); Geo o; o.v.resize(n); o.i.resize(g.i.size()); meshopt_remapVertexBuffer(o.v.data(),g.v.data(),g.v.size(),sizeof(Vtx),rm.data()); meshopt_remapIndexBuffer(o.i.data(),g.i.data(),g.i.size(),rm.data());
    size_t want=size_t(g.i.size()*keep)/3*3; std::vector<uint32_t> r(o.i.size()); size_t c=rough?meshopt_simplifySloppy(r.data(),o.i.data(),o.i.size(),&o.v[0].p.x,n,sizeof(Vtx),want,1.f,nullptr):meshopt_simplify(r.data(),o.i.data(),o.i.size(),&o.v[0].p.x,n,sizeof(Vtx),want,.05f,0,nullptr); r.resize(c);
    meshopt_optimizeVertexCache(r.data(),r.data(),c,n); std::vector<Vtx> v(n); v.resize(meshopt_optimizeVertexFetch(v.data(),r.data(),c,o.v.data(),n,sizeof(Vtx))); o.v=v; o.i=r; return o;
}
static BikeModel naked(id<MTLDevice> dev,const std::string&A){
    Model m=loadModel(A+"models/bike_naked/bike_naked.glb"); Geo part[4]; const float S=.00623f; BikeModel B; B.fw=v3(0,.2988f,.7332f); B.rw=v3(0,.3096f,-.7333f); B.pivot=v3(0,1.0f,.39f); B.axis=normalize(v3(0,1,-.5f));
    for(auto&p:m.parts){ float3 lo=v3(1e9,1e9,1e9),hi=-lo; for(auto&v:p.g.v){ float3 x=v3(v.p.x,v.p.y,v.p.z); lo=simd_min(lo,x); hi=simd_max(hi,x); } float3 c=(lo+hi)/2; auto is=[&](const char*s){ return p.mat.find(s)!=std::string::npos; }; auto nd=[&](const char*s){ return p.node.find(s)!=std::string::npos; }; if(nd("headlight glass")) continue;
        int k=fabsf(c.y-47.955f)<3&&fabsf(c.z+117.69f)<3?2:fabsf(c.y-49.7f)<2.5f&&fabsf(c.z-117.7f)<2.5f?3:c.z<-62-(160-c.y)*.5f+14?1:0; float3 o=k==2?v3(0,47.955f,-117.69f):k==3?v3(0,49.696f,117.7f):v3(0,0,0);
        bool paint=p.mat=="Paint"; for(auto&v:p.g.v){ v.p={(v.p.x-o.x)*S,(v.p.y-o.y)*S,-(v.p.z-o.z)*S}; v.n.z=-v.n.z; if(paint) v.mr={0,90,255,200}; if(is("Tires")){ v.col={34,33,32,255}; v.mr.y=205; } if(is("Glass")){ v.col={60,60,62,255}; v.mr={0,20,255,0}; } if(is("Seat")) v.mr={0,150,0,0}; if(is("Black_Paint")||is("Wheels")) v.mr.z=120; v.mr.y=std::max<uint8_t>(v.mr.y,30);
            if(nd("tail light")) v.col={210,10,8,255}; if(nd("projector")||nd("LED Lenses")){ v.col={235,226,205,255}; v.mr={0,60,46,255}; } if(nd("tail light LED")||nd("tail light glass")) v.mr={0,60,30,255}; }
        append(part[k],p.g); }
    for(int i=0;i<4;i++){ B.part[0][i]=upload(dev,simplify(part[i],.30f)); B.part[1][i]=upload(dev,simplify(part[i],.16f)); B.part[2][i]=upload(dev,simplify(part[i],.022f,true)); } return B;
}
static int tris(const Mesh*m,int n){ int c=0; for(int i=0;i<n;i++) c+=m[i].count/3; return c; }
void Models::load(id<MTLDevice> dev,id<MTLCommandQueue> q,const std::string&root){
    std::string A=root+"/assets/"; bike.push_back(naked(dev,A)); for(auto&b:bike) printf("bike: %d, %d, %d triangles\n",tris(b.part[0],4),tris(b.part[1],4),tris(b.part[2],4));
    // the rider: thicken the body into a leather suit
    Model m=loadModel(A+"models/rider.glb"); rig.init(m.skin); Geo g; for(auto&p:m.parts) append(g,p.g);
    for(auto&v:g.v){ float ax=fabsf(v.p.x), puff=v.p.y>150?0:ax>72?.5f:ax>20&&v.p.y>120?1.7f:v.p.y<16?1.3f:v.p.y<98?1.6f:2.3f; if(v.p.y>112&&v.p.y<148&&ax<9&&v.n.z<-.3f) puff+=3.0f*(1-ax/9); v.p.x+=v.n.x*puff; v.p.y+=v.n.y*puff; v.p.z+=v.n.z*puff; }
    suit[0]=upload(dev,g); suit[1]=upload(dev,simplify(g,.35f)); suit[2]=upload(dev,simplify(g,.08f));
    Model h=loadModel(A+"models/helmet.glb"); Geo k; float3 lo=v3(1e9,1e9,1e9),hi=-lo,gl=v3(0,0,0); int gn=0;
    for(auto&p:h.parts){ bool vis=p.node.find("Glass")!=std::string::npos; for(auto&v:p.g.v){ float3 x=v3(v.p.x,v.p.y,v.p.z); lo=simd_min(lo,x); hi=simd_max(hi,x); if(vis){ gl+=x; gn++; } } append(k,p.g); }
    float3 c=(lo+hi)/2; gl=gl/gn-c; float s=25.2f/(hi.x-lo.x), zf=gl.z<0?-1:1; int hj=rig.head; float3 at=m.skin.bind[hj]+v3(0,8.5f,2.5f);
    for(auto&v:k.v){ v.p={(v.p.x-c.x)*s*zf+at.x,(v.p.y-c.y)*s+at.y,(v.p.z-c.z)*s*zf+at.z}; v.n.x*=zf; v.n.z*=zf; v.mr.z=230; v.jn={uint8_t(hj),0,0,0}; v.wt={255,0,0,0}; }
    id<MTLTexture> hb=modelTex(dev,q,h,h.parts[0].base,true), ha=modelTex(dev,q,h,h.parts[0].arm,false); helmet[0]=upload(dev,simplify(k,.18f)); helmet[1]=upload(dev,simplify(k,.06f,true)); helmet[2]=upload(dev,simplify(k,.01f,true)); for(auto&x:helmet){ x.base=hb; x.arm=ha; }
    printf("rider: %d, %d, %d triangles; helmet %d, %d, %d\n",suit[0].count/3,suit[1].count/3,suit[2].count/3,helmet[0].count/3,helmet[1].count/3,helmet[2].count/3);
}

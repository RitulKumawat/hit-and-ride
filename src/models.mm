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
// a small board with a number for the tail of the bike, 20 cm wide; the digits are drawn with a few strokes
static void numberPlate(Geo&g,const std::string&n){
    typedef std::vector<float2> L; auto P=[](std::initializer_list<float> v){ L o; for(auto i=v.begin();i!=v.end();i+=2) o.push_back(simd_make_float2(*i,*(i+1))); return o; };
    static const std::vector<std::vector<L>> D={ {P({0,.3f,0,1.3f,.3f,1.6f,.7f,1.6f,1,1.3f,1,.3f,.7f,0,.3f,0,0,.3f})}, {P({.15f,1.25f,.58f,1.6f,.58f,0})}, {P({0,1.25f,.3f,1.6f,.7f,1.6f,1,1.3f,1,1.0f,0,0,1,0})}, {P({0,1.6f,1,1.6f,.5f,.95f,.75f,.95f,1,.7f,1,.3f,.7f,0,.3f,0,0,.3f})}, {P({.72f,0,.72f,1.6f,0,.45f,1,.45f})}, {P({1,1.6f,.1f,1.6f,.05f,.9f,.7f,1.0f,1,.72f,1,.3f,.7f,0,.3f,0,0,.25f})}, {P({.85f,1.6f,.25f,1.15f,0,.65f,0,.3f,.3f,0,.7f,0,1,.3f,1,.6f,.7f,.9f,.3f,.9f,0,.6f})}, {P({0,1.6f,1,1.6f,.35f,0})}, {P({.3f,.85f,0,1.1f,0,1.35f,.3f,1.6f,.7f,1.6f,1,1.35f,1,1.1f,.7f,.85f,.3f,.85f}),P({.3f,.85f,0,.6f,0,.3f,.3f,0,.7f,0,1,.3f,1,.6f,.7f,.85f})}, {P({.15f,0,.75f,.45f,1,.95f,1,1.3f,.7f,1.6f,.3f,1.6f,0,1.3f,0,1.0f,.3f,.7f,.7f,.7f,1,1.0f})} };
    softBox(g,v3(0,0,0),v3(.205f,.165f,.012f),.16f,{242,242,238,255},{0,90,200,0},24,8); if(n.empty()) return; const float k=std::min(.066f,.165f/(n.size()*1.42f)), w=.125f, x0=-(n.size()*1.42f-.42f)*k/2, y0=-.8f*k; const float z=-.0075f; auto dot=[&](float2 p){ return v3(x0+p.x*k,y0+p.y*k,z); }; auto tri=[&](float3 a,float3 b,float3 c){ const uint32_t i=uint32_t(g.v.size()); for(float3 p:{a,b,c}){ Vtx v={}; v.p={p.x,p.y,p.z}; v.n={0,0,-1}; v.col={14,14,16,255}; v.mr={0,110,60,0}; v.wt={255,0,0,0}; g.v.push_back(v); } g.i.insert(g.i.end(),{i,i+1,i+2}); };
    for(size_t c=0;c<n.size();c++) if(n[c]>='0'&&n[c]<='9') for(auto&l:D[n[c]-'0']) for(size_t i=0;i<l.size();i++){ const float2 o=simd_make_float2(float(c)*1.42f,0), a=l[i]+o; for(int q=0;q<8;q++){ const float u=q*.7854f, v=u+.7854f; tri(dot(a),dot(a+simd_make_float2(cosf(u),sinf(u))*w),dot(a+simd_make_float2(cosf(v),sinf(v))*w)); } if(i+1<l.size()){ const float2 b=l[i+1]+o, d=simd_normalize(b-a), m=simd_make_float2(-d.y,d.x)*w; tri(dot(a-m),dot(b-m),dot(b+m)); tri(dot(a-m),dot(b+m),dot(a+m)); } } }
void Models::names(id<MTLDevice> dev,id<MTLCommandQueue> q,const std::string&root){ std::vector<std::pair<std::string,std::string>> row; std::vector<Mesh> pl; for(auto&w:riderList()){ row.push_back({w.back,w.number}); Geo g; numberPlate(g,w.number); pl.push_back(upload(dev,g)); } letters=lettering(dev,q,root,row); plate=pl;
    if(bracket.empty()) for(auto&b:bikeList()){ Geo g; const float4 p=b.plate; for(float x:{-.040f,.040f}) tube(g,{v3(x*.7f,p.z,p.w),v3(x,(p.x+p.z)*.5f+.012f,(p.y+p.w)*.5f),v3(x,p.x+.035f,p.y+.012f)},.0065f,.0065f,8,{34,35,38,255},{120,95,60,0}); bracket.push_back(upload(dev,g)); } }
void Models::load(id<MTLDevice> dev,id<MTLCommandQueue> q,const std::string&root){
    std::string A=root+"/assets/"; bike=loadBikes(dev,q,root);
    // the rider: thicken the body into a leather suit
    Model m=loadModel(A+"models/rider.glb"); rig.init(m.skin); Geo g; for(auto&p:m.parts) append(g,p.g);
    for(auto&v:g.v){ float ax=fabsf(v.p.x), puff=v.p.y>150?0:ax>72?.75f:ax>20&&v.p.y>120?1.7f:v.p.y<98?.2f+1.4f*sstep(31,36,v.p.y):2.3f; v.p.x+=v.n.x*puff; v.p.y+=v.n.y*puff; v.p.z+=v.n.z*puff; }
    for(auto&v:g.v) v.mr={0,120,0,0}; outfit(g,rig); names(dev,q,root);
    { Geo l; l.v=g.v; std::vector<bool> on(rig.s.name.size()); for(size_t j=0;j<on.size();j++) for(int q=int(j);q>=0;q=rig.s.parent[q]) if(q==rig.arm[0]||q==rig.arm[1]||q==rig.leg[0]||q==rig.leg[1]){ on[j]=true; break; } auto limb=[&](uint32_t i){ const Vtx&v=g.v[i]; return (on[v.jn.x]?v.wt.x:0)+(on[v.jn.y]?v.wt.y:0)+(on[v.jn.z]?v.wt.z:0)+(on[v.jn.w]?v.wt.w:0)>150; }; for(size_t i=0;i<g.i.size();i+=3) if(limb(g.i[i])&&limb(g.i[i+1])&&limb(g.i[i+2])) l.i.insert(l.i.end(),{g.i[i],g.i[i+1],g.i[i+2]}); limbs=upload(dev,l); }
    suit[0]=upload(dev,g); suit[1]=upload(dev,simplify(g,.35f)); suit[2]=upload(dev,simplify(g,.08f));
    Model h=loadModel(A+"models/helmet.glb"); Geo k; float3 lo=v3(1e9,1e9,1e9),hi=-lo,gl=v3(0,0,0); int gn=0;
    for(auto&p:h.parts){ bool vis=p.node.find("Glass")!=std::string::npos; for(auto&v:p.g.v){ float3 x=v3(v.p.x,v.p.y,v.p.z); lo=simd_min(lo,x); hi=simd_max(hi,x); if(vis){ gl+=x; gn++; } } append(k,p.g); }
    float3 c=(lo+hi)/2; gl=gl/gn-c; float s=25.2f/(hi.x-lo.x), zf=gl.z<0?-1:1; int hj=rig.head; float3 at=m.skin.bind[hj]+v3(0,8.5f,2.5f);
    for(auto&v:k.v){ v.p={(v.p.x-c.x)*s*zf+at.x,(v.p.y-c.y)*s+at.y,(v.p.z-c.z)*s*zf+at.z}; v.n.x*=zf; v.n.z*=zf; v.mr.z=230; v.jn={uint8_t(hj),0,0,0}; v.wt={255,0,0,0}; }
    id<MTLTexture> hb=modelTex(dev,q,h,h.parts[0].base,true), ha=modelTex(dev,q,h,h.parts[0].arm,false); helmet[0]=upload(dev,simplify(k,.18f)); helmet[1]=upload(dev,simplify(k,.06f,true)); helmet[2]=upload(dev,simplify(k,.01f,true)); for(auto&x:helmet){ x.base=hb; x.arm=ha; }
    printf("rider: %d, %d, %d triangles; helmet %d, %d, %d\n",suit[0].count/3,suit[1].count/3,suit[2].count/3,helmet[0].count/3,helmet[1].count/3,helmet[2].count/3);
}

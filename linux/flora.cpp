// Linux version of src/flora.mm; only the part that talks to the graphics chip differs. (It began as the author's Windows version.)
#include "flora.h"
#include "models.h"
#include "math.h"
#include <sys/stat.h>
#include <map>
// what to cut out of which file: pieces belonging to one plant, how much of the leaves and wood to keep for near and middle distance
struct Want { const char*file, *node; float leaf0, leaf1, wood0, wood1; float4 tint; bool conifer=false; };
static bool leafy(const Part&p){ return p.mat.find("leaves")!=std::string::npos||p.mat.find("leaf")!=std::string::npos||p.mat=="fir_sapling_medium_twigs"; }
// leaves deep inside a bush get little light, and a bush as a whole is lit like a ball, not like a thousand flat leaves
static void shade(Geo&g,bool leaf,float3 lo,float3 hi,bool conifer){
    float H=hi.y-lo.y, R=0; float3 c=(lo+hi)/2; for(auto&v:g.v) R=std::max(R,hypotf(v.p.x-c.x,v.p.z-c.z)); R=std::max(R,.1f); float3 m=v3(c.x,lo.y+H*.40f,c.z), e=v3(R,H*.58f,R);
    for(auto&v:g.v){ float3 p=v3(v.p.x,v.p.y,v.p.z), n=v3(v.n.x,v.n.y,v.n.z), out; float ao, h=(p.y-lo.y)/H; if(conifer){ float x=p.x-c.x,z=p.z-c.z,r=hypotf(x,z), full=R*std::max(.06f,1.02f-h)*.86f+.10f; ao=lerpf(.26f,1,sstep(.12f,.95f,r/full)); out=normalize(v3(x/std::max(r,.01f),.55f,z/std::max(r,.01f))); }
        else { float3 q=(p-m)/e; float r=length(q); ao=lerpf(.24f,1,sstep(.25f,.95f,r))*lerpf(.45f,1,sstep(0,.40f,h)); out=normalize(q+v3(0,.25f,0)); }
        if(!leaf) ao*=.85f; n=normalize(leaf?n*.40f+out*.80f:n+out*.25f); v.n={n.x,n.y,n.z}; v.col={255,255,255,uint8_t(ao*255)}; } }
void FloraSet::load(id<MTLDevice> dev,id<MTLCommandQueue> q,const std::string&root,int biome,id<MTLRenderPipelineState> bake,id<MTLDepthStencilState> ds){
    auto C=[](float r,float g,float b){ return simd_make_float4(r,g,b,1); }; std::vector<Want> W; int ns=0;
    if(biome==COAST){ W={{"searsia_burchellii","large",.17f,.032f,.022f,.004f,C(.60f,.82f,.42f)},{"searsia_burchellii","medium",.22f,.045f,.030f,.006f,C(.68f,.86f,.43f)},{"searsia_burchellii","small",.60f,.16f,.09f,.02f,C(.78f,.90f,.45f)},{"searsia_lucida","lucida_a",.42f,.08f,.045f,.008f,C(.68f,.72f,.42f)},{"searsia_lucida","lucida_c",.50f,.10f,.06f,.011f,C(.76f,.76f,.42f)}}; ns=5; }
    if(biome==ALPINE){ W={{"searsia_burchellii","medium",.22f,.045f,.030f,.006f,C(.95f,1.12f,.62f)},{"searsia_burchellii","small",.60f,.16f,.09f,.02f,C(1.0f,1.12f,.60f)}}; ns=2; }
    if(biome==DESERT){ W={{"wild_rooibos_bush","bush_a",1,.30f,.7f,.10f,C(.98f,.74f,.60f)},{"wild_rooibos_bush","bush_b",1,.40f,.8f,.15f,C(1.08f,.80f,.62f)},{"searsia_lucida","lucida_c",.50f,.10f,.06f,.011f,C(.95f,.80f,.60f)},{"quiver_tree_01","",.25f,.06f,.30f,.05f,C(1.05f,1.0f,.9f)},{"quiver_tree_02","",1,1,.22f,.04f,C(1.05f,1.0f,.9f)}}; ns=3; }
    if(biome==COAST||biome==ALPINE) for(auto n:{"medium_a","medium_b","medium_c"}) W.push_back({"fir_sapling_medium",n,.34f,.085f,1,.18f,biome==COAST?C(.74f,.80f,.54f):C(.72f,.92f,.70f),true});
    if(W.empty()) return; any=true; std::map<std::string,Model> have; std::string M=root+"/assets/models/", K=root+"/assets/cache/plants/"; mkdir((root+"/assets/cache").c_str(),0755); mkdir(K.c_str(),0755); static std::map<std::string,id<MTLTexture>> tex; auto model=[&](const char*f)->Model&{ auto it=have.find(f); if(it==have.end()) it=have.emplace(f,loadModel(M+f+"/"+f+".gltf")).first; return it->second; };
    for(auto&w:W){
        Plant P; char key[200]; snprintf(key,sizeof key,"%s_%s_%d_%d_%d_%d_v5",w.file,w.node,int(w.leaf0*1000),int(w.leaf1*1000),int(w.wood0*1000),int(w.wood1*1000)); Geo g[4]; bool ok=true; for(int i=0;i<4;i++) ok&=readGeo(K+key+"_"+std::to_string(i),g[i]);
        if(!ok){ Model&m=model(w.file); Geo wood,leaf; for(auto&p:m.parts) if(p.node.find(w.node)!=std::string::npos){ if(p.mat.find("_twigs")!=std::string::npos&&!leafy(p)) continue; append(leafy(p)?leaf:wood,p.g); }
            float3 lo=v3(1e9,1e9,1e9),hi=-lo,c=v3(0,0,0); for(auto*x:{&wood,&leaf}) for(auto&v:x->v){ float3 p=v3(v.p.x,v.p.y,v.p.z); lo=simd_min(lo,p); hi=simd_max(hi,p); } int n=0; for(auto&v:wood.v) if(v.p.y<lo.y+.25f){ c+=v3(v.p.x,0,v.p.z); n++; } c/=float(std::max(n,1)); for(auto*x:{&wood,&leaf}) for(auto&v:x->v){ v.p.x-=c.x; v.p.z-=c.z; } lo-=c; hi-=c;
            shade(wood,false,lo,hi,w.conifer); shade(leaf,true,lo,hi,w.conifer); float most=w.conifer?7.f:3.6f; g[0]=w.wood0<1?simplify(wood,w.wood0,w.wood0<.2f):wood; g[1]=simplify(wood,w.wood1,true); if(leaf.i.size()){ g[2]=w.conifer?needles(leaf,w.leaf0,1.75f):w.leaf0<1?prune(leaf,w.leaf0,most):leaf; g[3]=w.conifer?needles(leaf,w.leaf1,3.1f):w.leaf1<1?prune(leaf,w.leaf1,most):leaf; } for(int i=0;i<4;i++) writeGeo(K+key+"_"+std::to_string(i),g[i]); }
        float R=0,lo=0,hi=0; for(int i=0;i<4;i+=2) for(auto&v:g[i].v){ R=std::max(R,hypotf(v.p.x,v.p.z)); lo=std::min(lo,v.p.y); hi=std::max(hi,v.p.y); } for(int i=0;i<2;i++){ P.wood[i]=upload(dev,g[i]); P.leaf[i]=upload(dev,g[2+i]); }
        // pictures: file names follow one pattern in all these models
        auto T=[&](const std::string&f)->id<MTLTexture>{ if(!tex[f]) tex[f]=loadTex(dev,q,M+w.file+"/textures/"+f,true); return tex[f]; }; std::string F=w.file; std::string a=F=="fir_sapling_medium"?F+"_branches_diff_2k.jpg":F=="quiver_tree_01"?F+"_trunk_diff_1k.jpg":F+"_diff_1k.jpg", b=F=="fir_sapling_medium"?F+"_twigs_diff_2k.jpg":F=="quiver_tree_01"?F+"_leaf_diff_1k.jpg":a; for(int i=0;i<2;i++){ P.wood[i].base=T(a); P.leaf[i].base=T(b); }
        P.info={R*1.02f,lo,(hi-lo)*1.02f,int(kind.size())*VIEWS,w.tint}; kind.push_back(P); }
    // photograph every plant from eight sides
    const int S=256, B=1024, n=int(kind.size())*VIEWS; auto mk=[&](MTLPixelFormat f,int s,int layers,int mips,bool dep=false){ return dev->newTexture(f,s,s,false,layers,mips); };
    impA=mk(MTLPixelFormatRGBA8Unorm_sRGB,S,n,9); impN=mk(MTLPixelFormatRGBA8Unorm,S,n,9); id<MTLTexture> ta=mk(MTLPixelFormatRGBA8Unorm_sRGB,B,1,3), tn=mk(MTLPixelFormatRGBA8Unorm,B,1,3), td=mk(MTLPixelFormatDepth32Float,B,1,1); id<MTLCommandBuffer> cb=q->commandBuffer();
    for(size_t k=0;k<kind.size();k++) for(int v=0;v<VIEWS;v++){ Plant&P=kind[k]; MTLRenderPassDescriptor r; r.colorAttachments[0].texture=ta; r.colorAttachments[1].texture=tn; for(int i=0;i<2;i++){ r.colorAttachments[i].loadAction=MTLLoadActionClear; } { const float c_[4]={float(.075),float(.085),float(.035),float(0)}; memcpy(r.colorAttachments[0].clearColor,c_,16); } { const float c_[4]={float(.5),float(.6),float(.95),float(.8)}; memcpy(r.colorAttachments[1].clearColor,c_,16); } r.depthAttachment.texture=td; r.depthAttachment.clearDepth=0; r.depthAttachment.loadAction=MTLLoadActionClear;
        float a=v*6.2831853f/VIEWS; struct { float4 dir; float hw,y0,h,pad; } u={simd_make_float4(sinf(a),0,cosf(a),0),P.info.halfW,P.info.y0,P.info.height,0}; id<MTLRenderCommandEncoder> e=cb->renderCommandEncoderWithDescriptor(r); e->setRenderPipelineState(bake); e->setVertexBytes(&u,sizeof u,0); e->setFragmentBytes(&P.info.tint,16,0);
        for(auto*m:{&P.wood[0],&P.leaf[0]}) if(m->count){ e->setVertexBuffer(m->vb,0,2); e->setFragmentTexture(m->base,0); e->drawIndexedPrimitives(MTLPrimitiveTypeTriangle,m->count,MTLIndexTypeUInt32,m->ib,0); } e->endEncoding();
        id<MTLBlitCommandEncoder> b=cb->blitCommandEncoder(); b->generateMipmapsForTexture(ta); b->generateMipmapsForTexture(tn); for(int i=0;i<2;i++) b->copyFromTexture(i?tn:ta,0,2,i?impN:impA,k*VIEWS+v,0); b->endEncoding(); }
    id<MTLBlitCommandEncoder> b=cb->blitCommandEncoder(); b->generateMipmapsForTexture(impA); b->generateMipmapsForTexture(impN); b->endEncoding(); cb->commit();
    int nt=int(kind.size())-ns; shrub={}; tree={}; shrub.first=0; shrub.kinds=ns; tree.first=ns; tree.kinds=nt;
    if(biome==COAST){ shrub.cell=2.15f; shrub.reach=410; shrub.nearRoad=1.5f; shrub.lo=.62f; shrub.hi=1.35f; shrub.lod0=10; shrub.lod1=34; shrub.slope=.42f; tree.cell=6.2f; tree.reach=1700; tree.nearRoad=7.5f; tree.lo=.62f; tree.hi=1.75f; tree.lod0=26; tree.lod1=80; tree.slope=.42f; }
    if(biome==ALPINE){ shrub.cell=2.8f; shrub.reach=240; shrub.nearRoad=2.0f; shrub.lo=.45f; shrub.hi=.95f; shrub.lod0=9; shrub.lod1=30; shrub.slope=.40f; tree.cell=5.5f; tree.reach=1350; tree.nearRoad=6; tree.lo=.85f; tree.hi=2.4f; tree.lod0=17; tree.lod1=48; tree.slope=.46f; }
    if(biome==DESERT){ shrub.cell=2.4f; shrub.reach=330; shrub.nearRoad=.9f; shrub.lo=.8f; shrub.hi=1.9f; shrub.lod0=9; shrub.lod1=28; shrub.slope=.30f; tree.cell=11; tree.reach=900; tree.nearRoad=4.5f; tree.lo=1.3f; tree.hi=2.7f; tree.lod0=22; tree.lod1=70; tree.slope=.25f; }
#ifdef __ANDROID__
    // ponytail: two factors tried on one phone (Adreno 810): real models come closer, pictures stop sooner. A quality setting if faster phones ask for it.
    { const float lk=getenv("PLANT_LOD")?atof(getenv("PLANT_LOD")):.4f, rk=getenv("PLANT_REACH")?atof(getenv("PLANT_REACH")):.5f; for(FloraU*u:{&shrub,&tree}){ u->lod0*=lk; u->lod1*=lk; u->reach*=rk; } }
#endif
    shrub.side=int(shrub.reach*2/shrub.cell/8+1)*8; tree.side=int(tree.reach*2/tree.cell/8+1)*8; tree.family=1; int t=0; for(auto&p:kind) t+=(p.wood[0].count+p.leaf[0].count)/3; printf("%zu kinds of plants, %d triangles up close\n",kind.size(),t/int(kind.size()));
}

#include "../third_party/stb_image_write.h"
void FloraSet::save(id<MTLDevice> dev,id<MTLCommandQueue> q,const std::string&dir) const {
    const int S=impA->width; auto t=dev->newTexture(MTLPixelFormatRGBA8Unorm_sRGB,S,S); std::vector<uint8_t> px(size_t(S)*S*4); for(int i=0;i<impA->arrayLength;i++){ auto cb=q->commandBuffer(); cb->blitCommandEncoder()->copyFromTexture(impA,i,0,t,0,0); cb->commit(); t->getBytes(px.data(),S*4); stbi_write_png((dir+"/plant-"+std::to_string(i/VIEWS)+"-"+std::to_string(i%VIEWS)+".png").c_str(),S,S,4,px.data(),S*4); } }

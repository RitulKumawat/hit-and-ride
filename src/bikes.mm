// The bikes. The street bike comes straight from its file; the others were cut into body, steering and wheels by tools/cut_bikes.py.
#include "models.h"
#include <sys/stat.h>
static double age(const std::string&f){ struct stat s; return stat(f.c_str(),&s)?0:s.st_mtimespec.tv_sec+s.st_mtimespec.tv_nsec*1e-9; }
// Three copies of each part, one for every distance, worked out once and kept on disk. part = the finest version, read only when a copy is missing.
static void copies(id<MTLDevice> dev,BikeModel&B,const std::string&cache,const std::string&src,std::function<void(Geo*)> read){
    static const float MOST[3]={104000,36000,4600}; auto name=[&](int l,int k){ return cache+"-"+std::to_string(k)+"-"+std::to_string(l)+".geo"; }; bool have=true; for(int i=0;i<12;i++) have&=age(name(i/4,i%4))>age(src);
    Geo part[4]; float all=0; if(!have){ read(part); for(auto&p:part) all+=p.i.size()/3; }
    for(int l=0;l<3;l++) for(int k=0;k<4;k++){ Geo o; if(!have){ const Geo&g=part[k]; const float want=std::min(1.f,MOST[l]/all)*g.i.size(); o=simplify(g,std::min(1.f,want/g.i.size())); if(o.i.size()>want*1.45f) o=simplify(o,want/o.i.size(),true); writeGeo(name(l,k),o); } else if(!readGeo(name(l,k),o)){ fprintf(stderr,"cannot read %s\n",name(l,k).c_str()); exit(1); } B.part[l][k]=upload(dev,o); } }
static BikeModel cut(id<MTLDevice> dev,id<MTLCommandQueue> q,const std::string&root,const std::string&id_){
    const std::string A=root+"/assets/models/bikes/"+id_; BikeModel B; FILE*f=fopen((A+".txt").c_str(),"r"); float v[14]; if(!f||fscanf(f," front %f %f %f %f rear %f %f %f %f pivot %f %f %f axis %f %f %f",v,v+1,v+2,v+3,v+4,v+5,v+6,v+7,v+8,v+9,v+10,v+11,v+12,v+13)!=14){ fprintf(stderr,"cannot read %s.txt: run tools/cut_bikes.py\n",A.c_str()); exit(1); } fclose(f);
    B.fw=v3(v[0],v[1],v[2]); B.fr=v[3]; B.rw=v3(v[4],v[5],v[6]); B.rr=v[7]; B.pivot=v3(v[8],v[9],v[10]); B.axis=v3(v[11],v[12],v[13]);
    copies(dev,B,root+"/assets/cache/bike-"+id_,A+"-0.geo",[&](Geo*p){ for(int k=0;k<4;k++) if(!readGeo(A+"-"+std::to_string(k)+".geo",p[k])){ fprintf(stderr,"cannot read %s-%d.geo\n",A.c_str(),k); exit(1); } });
    const char*pic[3]={"-base.png","-nor.png","-arm.png"}; for(int i=0;i<3;i++) if(age(A+pic[i])>0){ auto t=loadTex(dev,q,A+pic[i],i==0); B.tex|=1<<i; for(auto&l:B.part) for(auto&m:l) (i==0?m.base:i==1?m.nor:m.arm)=t; }
    if(age(A+"-plate.png")>0){ auto t=loadTex(dev,q,A+"-plate.png",true); B.tex|=1; for(auto&l:B.part) for(auto&m:l) m.base=t; } B.holes=B.tex&4; return B; }
static BikeModel street(id<MTLDevice> dev,const std::string&root){
    BikeModel B; B.fw=v3(0,.2988f,.7332f); B.rw=v3(0,.3096f,-.7333f); B.fr=.2988f; B.rr=.3096f; B.pivot=v3(0,1.0f,.39f); B.axis=normalize(v3(0,1,-.5f)); const std::string src=root+"/assets/models/bike_naked/bike_naked.glb"; copies(dev,B,root+"/assets/cache/bike-naked",src,[&](Geo*p){ streetBike(src,p); }); return B; }
std::vector<BikeModel> loadBikes(id<MTLDevice> dev,id<MTLCommandQueue> q,const std::string&root){
    static const char*const ID[5]={"naked","sport","cruiser","scrambler","nineteen"}; std::vector<BikeModel> v(5); auto*V=&v; const std::string*R=&root; dispatch_apply(5,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t i){ @autoreleasepool{ (*V)[i]=i?cut(dev,q,*R,ID[i]):street(dev,*R); } });
    for(int i=0;i<5;i++){ int n[3]={}; for(int l=0;l<3;l++) for(auto&m:v[i].part[l]) n[l]+=m.count/3; printf("bike: %-10s %d, %d, %d triangles\n",ID[i],n[0],n[1],n[2]); } return v; }

// a box with soft corners: e near 0 = sharp, 1 = ball
void softBox(Geo&g,float3 c,float3 size,float e,u8x4 col,u8x4 mr,int nu,int nv){
    const uint32_t base=uint32_t(g.v.size()); auto pw=[](float x,float k){ return copysignf(powf(fabsf(x),k),x); }; const float3 h=size/2; for(int i=0;i<=nv;i++) for(int j=0;j<=nu;j++){ float v=(float(i)/nv-.5f)*float(M_PI), u=float(j)/nu*6.2831853f, cv=cosf(v),sv=sinf(v),cu=cosf(u),su=sinf(u); float3 p=c+v3(pw(cv,e)*pw(cu,e),pw(sv,e),pw(cv,e)*pw(su,e))*h, n=v3(pw(cv,2-e)*pw(cu,2-e),pw(sv,2-e),pw(cv,2-e)*pw(su,2-e))/h; float l=length(n); n=l>1e-9f?n/l:v3(0,sv>0?1:-1,0); Vtx x={}; x.p={p.x,p.y,p.z}; x.n={n.x,n.y,n.z}; x.uv={.01f,.01f}; x.col=col; x.mr=mr; x.wt={255,0,0,0}; g.v.push_back(x); }
    for(int i=0;i<nv;i++) for(int j=0;j<nu;j++){ uint32_t a=base+i*(nu+1)+j, b=a+1, d=a+nu+1, e_=d+1; for(uint32_t k:{a,b,e_,a,e_,d}) g.i.push_back(k); } }

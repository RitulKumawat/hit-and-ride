// What a rider wears over the leather suit: boots, gloves with cuffs, plates on shoulders, elbows and knees, a hump on the back,
// a name and a number. Built from rings of points round the model's own bones (rest position, arms out sideways, centimetres).
#include "models.h"
#ifdef __APPLE__
#import <CoreText/CoreText.h>
#endif
enum { BOOT=20, CUFF=21, PLATE=22, HUMP=23, TINTED=24 };                 // tells the shader what it is painting (Vtx.mr.w)
struct Ring { float3 c, u, v; float down, sq; int j0, j1; float w; };      // centre, half axes, how far it reaches against v (times), squareness (1 round, .3 box), two joints and the share of the second
static float pw(float x,float k){ return copysignf(powf(fabsf(x),k),x); }
static Vtx point(float3 p,int kind,int j0,int j1,float w){ Vtx x={}; x.p={p.x,p.y,p.z}; x.col={40,40,40,255}; x.mr={0,120,0,uint8_t(kind)}; uint8_t b=uint8_t(std::clamp(w,0.f,1.f)*255); x.jn={uint8_t(j0),uint8_t(j1),0,0}; x.wt={uint8_t(255-b),b,0,0}; return x; }
// a closed skin over a row of rings
static void tube(Geo&g,const std::vector<Ring>&R,int n,int kind){
    const uint32_t base=uint32_t(g.v.size()), m=uint32_t(R.size()); size_t first=g.i.size(); float3 mid=v3(0,0,0); for(auto&r:R) mid+=r.c/float(m);
    for(auto&r:R) for(int i=0;i<n;i++){ float a=6.2831853f*i/n, c=cosf(a), s=sinf(a), k=s<0?std::min(r.sq,.45f):r.sq; g.v.push_back(point(r.c+r.u*pw(c,r.sq)+r.v*(pw(s,k)*(s<0?r.down:1)),kind,r.j0,r.j1,r.w)); }
    for(int e=0;e<2;e++){ auto&r=e?R.back():R.front(); g.v.push_back(point(r.c,kind,r.j0,r.j1,r.w)); }
    for(uint32_t q=0;q+1<m;q++) for(int i=0;i<n;i++){ uint32_t a=base+q*n+i, b=base+q*n+(i+1)%n, c=a+n, d=b+n; for(uint32_t k:{a,b,d,a,d,c}) g.i.push_back(k); }
    for(int i=0;i<n;i++){ uint32_t a=base+i,b=base+(i+1)%n,c=base+m*n; for(uint32_t k:{b,a,c}) g.i.push_back(k); a+=(m-1)*n; b+=(m-1)*n; for(uint32_t k:{a,b,c+1}) g.i.push_back(k); }
    auto P=[&](uint32_t i){ auto&p=g.v[i].p; return v3(p.x,p.y,p.z); }; std::vector<float3> N(g.v.size()-base,v3(0,0,0)); float out=0;
    for(size_t i=first;i<g.i.size();i+=3){ float3 a=P(g.i[i]),b=P(g.i[i+1]),c=P(g.i[i+2]),f=cross(b-a,c-a); out+=dot(f,(a+b+c)/3-mid); for(int k=0;k<3;k++) N[g.i[i+k]-base]+=f; }
    if(out<0){ for(size_t i=first;i<g.i.size();i+=3) std::swap(g.i[i+1],g.i[i+2]); for(auto&x:N) x=-x; }
    for(size_t i=0;i<N.size();i++){ float l=length(N[i]); float3 q=l>1e-9f?N[i]/l:v3(0,1,0); g.v[base+i].n={q.x,q.y,q.z}; } }
static void plate(Geo&g,float3 c,float3 size,float e,int kind,int j){ size_t b=g.v.size(); softBox(g,c,size,e,{40,40,40,255},{0,90,0,uint8_t(kind)},20,12); for(size_t i=b;i<g.v.size();i++){ g.v[i].jn={uint8_t(j),0,0,0}; g.v[i].wt={255,0,0,0}; } }
void outfit(Geo&g,const Rider&r){
    // the model is barefoot: away with everything below the ankle
    { std::vector<uint32_t> keep; for(size_t i=0;i<g.i.size();i+=3){ bool foot=true; for(int k=0;k<3;k++) foot&=g.v[g.i[i+k]].p.y<11.5f; if(!foot) for(int k=0;k<3;k++) keep.push_back(g.i[i+k]); } g.i=keep; }
    Geo L; const int S=r.shin[0],F=r.foot[0],T=r.toe[0],A=r.fore[0],H=r.hand[0];
    // boot, lower half: rings from the heel to the toes, flat underneath, with a heel
    { static const float Z[14][3]={{-10.6f,1.3f,6.0f},{-9.9f,3.0f,9.4f},{-8.2f,4.0f,12},{-5,4.6f,13.5f},{-2,4.7f,13.3f},{1.5f,4.8f,12},{4.5f,5.0f,10.2f},{7.5f,5.4f,8.6f},{10.5f,5.7f,7.5f},{13.5f,5.5f,6.7f},{16,4.8f,5.9f},{18,3.7f,5.1f},{19.3f,2.3f,4.2f},{19.9f,.7f,3.2f}}; std::vector<Ring> R;
      for(auto&q:Z){ float z=q[0], cx=15.2f+(z+3.1f)*.0827f+.55f*sstep(2,9,z), low=-1.35f+std::max(0.f,z-12.5f)*.14f+.95f*sstep(-4.6f,-3.4f,z)*(1-sstep(2.5f,5.5f,z)), cy=2.7f, up=q[2]-cy; R.push_back({v3(cx,cy,z),v3(q[1],0,0),v3(0,up,0),(cy-low)/up,.80f,F,T,sstep(7,13,z)}); } tube(L,R,30,BOOT); }
    // boot, shaft: rings up the shin, folded over at the top
    { static const float Y[11][5]={{4.5f,15.3f,-3.3f,3.7f,4.6f},{8.5f,15.3f,-3.3f,4.5f,5.6f},{13,15.0f,-3.7f,4.5f,5.3f},{18,14.6f,-4.3f,5.0f,5.4f},{23,14.3f,-4.5f,5.7f,6.0f},{28,14.0f,-4.4f,6.3f,6.6f},{32,13.8f,-4.2f,6.8f,7.1f},{34.4f,13.6f,-4.1f,7.3f,7.6f},{35.4f,13.5f,-4.1f,7.1f,7.4f},{35.2f,13.5f,-4.1f,6.3f,6.6f},{31,13.8f,-4.2f,5.6f,5.9f}}; std::vector<Ring> R;
      for(auto&q:Y) R.push_back({v3(q[1],q[0],q[2]),v3(q[3],0,0),v3(0,0,q[4]),1,.95f,F,S,sstep(7,15,q[0])}); tube(L,R,30,BOOT); }
    plate(L,v3(14.2f,24.5f,2.0f),v3(8.6f,17,3.6f),.55f,TINTED,S); plate(L,v3(19.6f,10.2f,-3.2f),v3(2.6f,6.6f,6.8f),.6f,PLATE,F); plate(L,v3(11.0f,10.2f,-3.2f),v3(2.4f,6.4f,6.6f),.6f,PLATE,F);         // shin, ankle outside and inside
    // glove: a cuff over the sleeve and a hard shell over the knuckles
    { static const float X[8][3]={{61,4.9f,4.6f},{58.4f,5.5f,5.2f},{58,6.1f,5.8f},{61,5.8f,5.5f},{65,5.0f,4.7f},{68.5f,4.4f,4.0f},{71.5f,4.2f,3.5f},{73.5f,3.3f,2.6f}}; std::vector<Ring> R; for(auto&q:X) R.push_back({v3(q[0],142,-3.4f),v3(0,0,q[1]),v3(0,q[2],0),1,.95f,A,H,sstep(65,71,q[0])}); tube(L,R,24,CUFF); }
    plate(L,v3(78.2f,144.2f,-1.6f),v3(6.4f,2.6f,8.6f),.55f,PLATE,H);
    // hard plates where a rider touches the road first
    plate(L,v3(22.5f,148.6f,-3),v3(11,5.2f,10),.62f,TINTED,r.arm[0]); plate(L,v3(45.6f,141.2f,-9.4f),v3(9.5f,7.6f,3.4f),.6f,PLATE,A); plate(L,v3(18.6f,50.5f,-.2f),v3(3.6f,11,7.8f),.55f,TINTED,S);
    // the other side is the same in a mirror
    auto far=[&](int j){ const int*a[]={r.arm,r.fore,r.hand,r.leg,r.shin,r.foot,r.toe}; for(auto p:a) if(p[0]==j) return p[1]; return j; }; Geo M=L; for(auto&v:M.v){ v.p.x=-v.p.x; v.n.x=-v.n.x; v.jn.x=uint8_t(far(v.jn.x)); v.jn.y=uint8_t(far(v.jn.y)); } for(size_t i=0;i<M.i.size();i+=3) std::swap(M.i[i+1],M.i[i+2]);
    // the hump between helmet and back that racing suits have
    { static const float Y[11][4]={{113,-7.7f,4.4f,-.6f},{117,-9.2f,5.8f,1.0f},{122,-11.1f,6.9f,2.5f},{128,-13.0f,7.7f,3.8f},{134,-13.8f,8.2f,4.6f},{140,-13.4f,8.4f,4.9f},{145,-12.0f,8.1f,4.7f},{149,-10.2f,7.3f,3.8f},{152,-8.8f,6.0f,2.2f},{153.6f,-8.0f,4.4f,.5f},{154,-7.8f,2.4f,-.8f}}; std::vector<Ring> R; for(auto&q:Y) R.push_back({v3(0,q[0],q[1]+3),v3(q[2],0,0),v3(0,0,-(3+q[3])),.6f,.72f,r.sp1,r.sp2,sstep(113,128,q[0])}); tube(g,R,30,HUMP); }
    append(g,L); append(g,M); }
// one row for every rider: the name for the lower back, the number for the hump
#ifdef __APPLE__          // on Windows: win/paint.cpp
id<MTLTexture> lettering(id<MTLDevice> dev,id<MTLCommandQueue> q,const std::string&root,const std::vector<std::pair<std::string,std::string>>&row){
    const int W=640,RH=128,Hh=RH*int(row.size()); std::vector<uint8_t> px(W*Hh,0); CGColorSpaceRef cs=CGColorSpaceCreateDeviceGray(); CGContextRef c=CGBitmapContextCreate(px.data(),W,Hh,8,W,cs,kCGImageAlphaNone); CGContextSetShouldSmoothFonts(c,false);
    NSData*fd=[NSData dataWithContentsOfFile:[NSString stringWithFormat:@"%s/assets/fonts/BarlowCondensed-BlackItalic.ttf",root.c_str()]]; CTFontDescriptorRef ds=CTFontManagerCreateFontDescriptorFromData((__bridge CFDataRef)fd); CGFloat one[2]={1,1}; CGColorRef white=CGColorCreate(cs,one);
    auto text=[&](const std::string&s,float x0,float x1,int r){ if(s.empty()) return; CTFontRef f=CTFontCreateWithFontDescriptor(ds,150,nullptr); NSDictionary*at=@{(id)kCTFontAttributeName:(__bridge id)f,(id)kCTForegroundColorAttributeName:(__bridge id)white}; CTLineRef l=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)[[NSAttributedString alloc]initWithString:@(s.c_str()) attributes:at]);
        CGRect b=CTLineGetBoundsWithOptions(l,kCTLineBoundsUseGlyphPathBounds); float room=x1-x0-8, sy=(RH-14)/b.size.height, sx=std::min(sy,float(room/b.size.width)), y=Hh-RH*(r+1)+7; CGContextSaveGState(c); CGContextTranslateCTM(c,(x0+x1)/2-b.size.width*sx/2,y); CGContextScaleCTM(c,sx,sy); CGContextSetTextPosition(c,-b.origin.x,-b.origin.y); CTLineDraw(l,c); CGContextRestoreGState(c); CFRelease(l); CFRelease(f); };
    for(int r=0;r<int(row.size());r++){ text(row[r].first,0,480,r); text(row[r].second,512,640,r); } CGColorRelease(white); CGContextRelease(c); CGColorSpaceRelease(cs);
    MTLTextureDescriptor*d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm width:W height:Hh mipmapped:YES]; id<MTLTexture> t=[dev newTextureWithDescriptor:d]; [t replaceRegion:MTLRegionMake2D(0,0,W,Hh) mipmapLevel:0 withBytes:px.data() bytesPerRow:W]; id<MTLCommandBuffer> cb=[q commandBuffer]; id<MTLBlitCommandEncoder> e=[cb blitCommandEncoder]; [e generateMipmapsForTexture:t]; [e endEncoding]; [cb commit]; return t; }
#endif

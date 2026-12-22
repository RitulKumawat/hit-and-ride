#import <CoreText/CoreText.h>
#include "ui.h"
#include "../third_party/stb_image.h"
static float2 f2(float x,float y){ return simd_make_float2(x,y); }
static float4 f4(float x,float y,float z,float w){ return simd_make_float4(x,y,z,w); }
void UI::init(id<MTLDevice> d,const std::string&root){
    dev=d; const char*n[FONTS]={"BlackItalic","BoldItalic","SemiBold","Medium","Black","Bold","MediumItalic","SemiBoldItalic"};
    for(int i=0;i<FONTS;i++){ NSData*b=[NSData dataWithContentsOfFile:[NSString stringWithFormat:@"%s/assets/fonts/BarlowCondensed-%s.ttf",root.c_str(),n[i]]]; if(!b){ fprintf(stderr,"no font %s\n",n[i]); exit(1);} font[i]=(void*)CTFontManagerCreateFontDescriptorFromData((__bridge CFDataRef)b); }
    MTLTextureDescriptor*t=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm width:2048 height:2048 mipmapped:NO]; atlas=[d newTextureWithDescriptor:t];
    t=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm_sRGB width:1024 height:640 mipmapped:NO]; t.textureType=MTLTextureType2DArray; t.arrayLength=12; pics=[d newTextureWithDescriptor:t];
    for(auto&b:buf) b=[d newBufferWithLength:sizeof(UIV)*60000 options:0];
}
void UI::begin(int ow,int oh){ H=1080; k=oh/H; W=ow/k; v.clear(); seen.clear(); }
void UI::setPic(int s,const std::string&file){ int w,h,c; uint8_t*p=stbi_load(file.c_str(),&w,&h,&c,4); if(!p) return; if(w==1024&&h==640) [pics replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0 slice:s withBytes:p bytesPerRow:w*4 bytesPerImage:0]; stbi_image_free(p); }
void UI::quad(const float2*p,const float2*uv,float4 c0,float4 c1,float4 box,float4 kind,bool down){ const int o[6]={0,1,2,2,1,3}; for(int i:o){ UIV q; q.pos=p[i]; q.uv=uv[i]; q.col=(down?i>=2:i&1)?c1:c0; q.box=box; q.kind=kind; v.push_back(q); } }
void UI::box(float x,float y,float w,float h,float4 c,float r,float soft,float border,float skew){
    float m=1+soft, sk=skew*h; float2 a=f2(-w/2-m,-h/2-m),b=f2(w/2+m,h/2+m), uv[4]={a,f2(b.x,a.y),f2(a.x,b.y),b}, p[4]; for(int i=0;i<4;i++) p[i]=f2(x+w/2+uv[i].x-uv[i].y/h*sk,y+h/2+uv[i].y);
    quad(p,uv,c,c,f4(w/2,h/2,r,soft>0?soft:border>0?.001f:0),f4(0,border,0,0)); }
void UI::fade(float x,float y,float w,float h,float4 a,float4 b,bool down){ float2 p[4]={f2(x,y),f2(x+w,y),f2(x,y+h),f2(x+w,y+h)}, uv[4]={}; quad(p,uv,a,b,f4(1e6,1e6,0,0),f4(0,0,0,0),down); }
void UI::line(const std::vector<float2>&p,float w,float4 c,bool closed){
    int n=int(p.size()); if(n<2) return; int e=closed?n:n-1; float hw=w/2+1; std::vector<float2> nn(n);
    for(int i=0;i<n;i++){ float2 a=closed||i?p[(i+n-1)%n]:p[i], b=closed||i<n-1?p[(i+1)%n]:p[i], d=b-a; float l=simd_length(d); d=l>1e-6f?d/l:f2(1,0); nn[i]=f2(-d.y,d.x); }
    for(int i=0;i<e;i++){ int j=(i+1)%n; float2 q[4]={p[i]+nn[i]*hw,p[j]+nn[j]*hw,p[i]-nn[i]*hw,p[j]-nn[j]*hw}, uv[4]={f2(0,hw),f2(0,hw),f2(0,-hw),f2(0,-hw)}; quad(q,uv,c,c,f4(1e6,w/2,0,0),f4(0,0,0,0)); } }
void UI::arc(float x,float y,float r,float a0,float a1,float w,float4 c){ int n=std::max(4,int(fabsf(a1-a0)*r/6)); std::vector<float2> p; for(int i=0;i<=n;i++){ float a=a0+(a1-a0)*i/n; p.push_back(f2(x+sinf(a)*r,y-cosf(a)*r)); } line(p,w,c); }
void UI::pic(int s,float x,float y,float w,float h,float r,float4 t,float skew,float u0,float u1){ float sk=skew*h; float2 uv[4]={f2(0,0),f2(1,0),f2(0,1),f2(1,1)}, p[4]; for(int i=0;i<4;i++) p[i]=f2(x+uv[i].x*w+(.5f-uv[i].y)*sk,y+uv[i].y*h); quad(p,uv,t,t,f4(w/2,h/2,r,std::min(1.f,1.6f*h/w)),f4(2,s,u0,u1)); }          // pictures are 1.6 times as wide as high: wider boxes cut off top and bottom
static float noise(float x,float y){ return vnoise(x+400,y+400); }
void UI::icon(Icon i,float x,float y,float s,float4 c){
    auto P=[&](float a,float b){ return f2(x+a*s,y+b*s); }; const float w=s*.085f; const float2 o=f2(x,y); (void)o;
    if(i==PIN){ arc(x,y-.13f*s,.19f*s,0,6.2832f,.19f*s,c); for(int q=-6;q<=6;q++){ float a=q/6.f; line({P(a*.225f,.02f+.035f*(1-fabsf(a))),P(0,.45f)},s*.05f,c); } }          // a ring with a tail
    if(i==ROADWAY){ line({P(-.44f,.40f),P(-.13f,-.40f)},w*1.3f,c); line({P(.44f,.40f),P(.13f,-.40f)},w*1.3f,c); line({P(0,-.36f),P(0,-.22f)},w*.9f,c); line({P(0,-.08f),P(0,.10f)},w*1.1f,c); line({P(0,.24f),P(0,.42f)},w*1.3f,c); }
    if(i==BENDS){ std::vector<float2> p; for(int k=0;k<=24;k++){ float t=k/24.f; p.push_back(P(.27f*sinf(t*6.2832f)*(1-.25f*t),.42f-.74f*t)); } line(p,w*1.4f,c); line({P(-.17f,-.19f),P(.0f,-.42f),P(.17f,-.19f)},w*1.4f,c); }
    if(i==LAPS){ arc(x,y,.34f*s,.75f,6.0f,w*1.4f,c); line({P(-.19f,-.50f),P(.00f,-.335f),P(-.20f,-.18f)},w*1.4f,c); }
    if(i==WATCH){ arc(x,y+.06f*s,.35f*s,0,6.2832f,w*1.3f,c); line({P(0,.06f),P(.13f,-.12f)},w*1.3f,c); line({P(-.11f,-.42f),P(.11f,-.42f)},w*1.3f,c); line({P(.30f,-.28f),P(.37f,-.21f)},w*1.3f,c); }
    if(i==FLAG){ line({P(-.40f,-.44f),P(-.40f,.46f)},w*1.2f,c); for(int a=0;a<5;a++) for(int b=0;b<4;b++){ float4 q=c; if((a+b)&1) q.w*=.22f; float x0=-.36f+a*.16f, y0=-.40f+b*.145f+.045f*sinf(a*1.25f); box(x+x0*s,y+y0*s,.16f*s,.145f*s,q); } }
    if(i==CUP){ line({P(-.24f,-.40f),P(.24f,-.40f)},w*1.3f,c); line({P(-.24f,-.40f),P(-.20f,-.06f),P(0,.10f),P(.20f,-.06f),P(.24f,-.40f)},w*1.3f,c); arc(x-.26f*s,y-.24f*s,.13f*s,3.4f,6.2f,w,c); arc(x+.26f*s,y-.24f*s,.13f*s,.1f,2.9f,w,c); line({P(0,.10f),P(0,.34f)},w*1.3f,c); line({P(-.20f,.40f),P(.20f,.40f)},w*1.6f,c); } }
// The name of the game as a painted sign: the first word slightly worn, the second drawn with a dry brush. Three channels: first word, second word, how worn the paint is.
static const int LW=2048, LH=560;
void UI::makeLogo(const std::string&a,const std::string&b){
    std::vector<uint8_t> px[2]={std::vector<uint8_t>(LW*LH,0),std::vector<uint8_t>(LW*LH,0)}, out(LW*LH*4,255); const float tilt=.058f, cs_=cosf(tilt), sn=sinf(tilt); float wide[2]={}, S=100, x0=66, gap=0; const std::string w[2]={a,b};
    auto make=[&](const std::string&s,float size){ CTFontRef f=CTFontCreateWithFontDescriptor((CTFontDescriptorRef)font[BLACK_I],size,nullptr); CGFloat one[2]={1,1}; CGColorSpaceRef g=CGColorSpaceCreateDeviceGray(); CGColorRef c=CGColorCreate(g,one); NSMutableAttributedString*q=[[NSMutableAttributedString alloc]initWithString:@(s.c_str()) attributes:@{(id)kCTFontAttributeName:(__bridge id)f,(id)kCTForegroundColorAttributeName:(__bridge id)c}]; for(size_t k=0;k<s.size();k++) if(s[k]==' ') [q addAttribute:(id)kCTKernAttributeName value:@(-size*.10f) range:NSMakeRange(k,1)]; CTLineRef l=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)q); CFRelease(f); CGColorRelease(c); CGColorSpaceRelease(g); return l; };
    for(int i=0;i<2;i++){ CTLineRef l=make(w[i],100); wide[i]=CTLineGetTypographicBounds(l,0,0,0); CFRelease(l); } S=std::min(100*(LW-190)/((wide[0]+wide[1]+13)*cs_),470.f); gap=S*.13f;
    float x=0; for(int i=0;i<2;i++){ CGColorSpaceRef g=CGColorSpaceCreateDeviceGray(); CGContextRef c=CGBitmapContextCreate(px[i].data(),LW,LH,8,LW,g,kCGImageAlphaNone); CGContextSetShouldSmoothFonts(c,false); CGContextTranslateCTM(c,x0,78); CGContextRotateCTM(c,tilt); CGContextSetTextPosition(c,x,i?-S*.012f:0); CTLineRef l=make(w[i],i?S*1.045f:S); CTLineDraw(l,c); CFRelease(l); CGContextRelease(c); CGColorSpaceRelease(g); x+=wide[i]*S/100+gap; }
    auto at=[&](int i,float X,float Y){ int xi=int(X),yi=int(Y); if(xi<0||yi<0||xi>=LW-1||yi>=LH-1) return 0.f; float u=X-xi,v=Y-yi; const uint8_t*p=&px[i][yi*LW+xi]; return lerpf(lerpf(p[0],p[1],u),lerpf(p[LW],p[LW+1],u),v)/255; };
    const float end=x0+(x-gap)*cs_; uint8_t*O=out.data(); dispatch_apply(LH,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t yy){ for(int xx=0;xx<LW;xx++){ const int y=int(yy); float up=LH-1-y, al=xx*cs_+up*sn, ac=-xx*sn+up*cs_;          // along the stroke, across it
            // the red word: rough edges everywhere, and at the end of the word the brush runs dry and drags its hairs to the right
            const float late=sstep(end-150,end-10,xx), hair=noise(ac*.30f+90,al*.0022f), wob=noise(ac*.13f,al*.0035f)-.5f, slip=wob*15+(10+88*late)*std::max(0.f,hair-.56f)/.44f, ex=(noise(xx*.060f,y*.060f)-.5f)*9+(noise(xx*.19f+7,y*.19f)-.5f)*6, ey=(noise(xx*.055f+50,y*.055f)-.5f)*8;
            const float X=xx+ex-slip*cs_, Y=y+ey+slip*sn; float B=(at(1,X-.5f,Y)+at(1,X+.5f,Y)+at(1,X,Y-.5f)+at(1,X,Y+.5f))*.25f; B=sstep(.30f,.70f,B); const float dry=noise(ac*.27f+17,al*.0040f+3)*.62f+noise(ac*.85f,al*.013f)*.38f; B*=1-sstep(.735f-.17f*late,.80f-.13f*late,dry)*.94f;
            auto rot=[&](float f,float ph){ return noise((xx*.86f+y*.51f)*f+ph,(y*.86f-xx*.51f)*f+ph*.7f); }; const float blot=.45f*rot(.008f,3)+.30f*noise(xx*.017f,y*.017f)+.25f*rot(.037f,11), chip=rot(.070f,21)*.5f+noise(xx*.21f+5,y*.21f)*.3f+rot(.40f,8)*.2f;
            float A=at(0,xx,y)*(1-sstep(.755f,.79f,chip)*.62f); const float scratch=sstep(.82f,.94f,noise(ac*.75f+31,al*.010f))*(1-B), worn=1-.12f*sstep(.42f,.70f,blot)*(1-.55f*B)-.20f*scratch-.12f*sstep(120,430,y); uint8_t*q=O+(y*LW+xx)*4; q[0]=uint8_t(std::clamp(A,0.f,1.f)*255); q[1]=uint8_t(std::clamp(B,0.f,1.f)*255); q[2]=uint8_t(std::clamp(worn,0.f,1.f)*255); } });
    MTLTextureDescriptor*t=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:LW height:LH mipmapped:YES]; art=[dev newTextureWithDescriptor:t]; [art replaceRegion:MTLRegionMake2D(0,0,LW,LH) mipmapLevel:0 withBytes:out.data() bytesPerRow:LW*4]; id<MTLCommandQueue> q=[dev newCommandQueue]; id<MTLCommandBuffer> cb=[q commandBuffer]; id<MTLBlitCommandEncoder> e=[cb blitCommandEncoder]; [e generateMipmapsForTexture:art]; [e endEncoding]; [cb commit]; }
float UI::logo(float x,float y,float w,float4 a,float4 b){ const float h=w*LH/LW; float2 uv[4]={f2(0,0),f2(1,0),f2(0,1),f2(1,1)}; for(int pass=0;pass<2;pass++){ float d=pass?0:w*.006f; float4 s=f4(0,0,0,.55f*a.w), c0=pass?a:s, c1=pass?b:s; float2 p[4]; for(int i=0;i<4;i++) p[i]=f2(x+d+uv[i].x*w,y+d*1.3f+uv[i].y*h); quad(p,uv,c0,c0,f4(c1.x,c1.y,c1.z,0),f4(3,0,0,0)); } return h; }
const UI::Glyph&UI::glyph(uint32_t ch,int size,Font f){
    uint64_t key=uint64_t(ch)|uint64_t(size)<<32|uint64_t(f)<<48; auto it=glyphs.find(key); if(it!=glyphs.end()) return it->second;
    uint64_t sk=uint64_t(size)<<8|f; if(!sized.count(sk)) sized[sk]=(void*)CTFontCreateWithFontDescriptor((CTFontDescriptorRef)font[f],size,nullptr); CTFontRef F=(CTFontRef)sized[sk];
    UniChar u[2]={UniChar(ch),0}; CGGlyph g=0; CTFontGetGlyphsForCharacters(F,u,&g,1); CGRect r; CGSize ad; CTFontGetBoundingRectsForGlyphs(F,kCTFontOrientationHorizontal,&g,&r,1); CTFontGetAdvancesForGlyphs(F,kCTFontOrientationHorizontal,&g,&ad,1);
    int ox=int(floor(r.origin.x))-1, oy=int(floor(r.origin.y))-1, w=int(ceil(r.origin.x+r.size.width))+1-ox, h=int(ceil(r.origin.y+r.size.height))+1-oy; Glyph q={}; q.adv=ad.width;
    if(r.size.width>0){ if(px+w+2>2048){ px=2; py+=row+2; row=0; } if(py+h+2>2048){ glyphs.clear(); px=py=2; row=0; }
        std::vector<uint8_t> b(size_t(w)*h,0); CGColorSpaceRef cs=CGColorSpaceCreateDeviceGray(); CGContextRef c=CGBitmapContextCreate(b.data(),w,h,8,w,cs,kCGImageAlphaNone); CGContextSetGrayFillColor(c,1,1); CGContextSetShouldSmoothFonts(c,false); CGPoint at=CGPointMake(-ox,-oy); CTFontDrawGlyphs(F,&g,&at,1,c); CGContextRelease(c); CGColorSpaceRelease(cs);
        [atlas replaceRegion:MTLRegionMake2D(px,py,w,h) mipmapLevel:0 withBytes:b.data() bytesPerRow:w]; q.u0=px/2048.f; q.v0=py/2048.f; q.u1=(px+w)/2048.f; q.v1=(py+h)/2048.f; q.w=w; q.h=h; q.ox=ox; q.oy=-oy-h; px+=w+2; row=std::max(row,h); }
    return glyphs[key]=q; }
static std::vector<uint32_t> chars(const std::string&s){ std::vector<uint32_t> o; for(size_t i=0;i<s.size();){ uint8_t c=s[i]; uint32_t u=c; int n=c<0x80?1:c<0xE0?2:c<0xF0?3:4; if(n>1){ u=c&(0xFF>>(n+1)); for(int k=1;k<n&&i+k<s.size();k++) u=u<<6|(s[i+k]&63); } o.push_back(u); i+=n; } return o; }
float UI::width(const std::string&s,float size,Font f,float track){ int px_=std::max(6,int(roundf(size*k))); float w=0; for(auto c:chars(s)) w+=glyph(c,px_,f).adv/k+track; return w-(s.empty()?0:track); }
float UI::text(const std::string&s,float x,float y,float size,float4 c,Font f,int align,float track){
    int p=std::max(6,int(roundf(size*k))); float w=width(s,size,f,track); if(align==1) x-=w/2; if(align==2) x-=w; if(watch&&c.w>.2f) seen.push_back({x,y-size*.70f,x+w,y,s}); float X=x*k,Y=roundf(y*k);
    for(auto ch:chars(s)){ const Glyph g=glyph(ch,p,f); if(g.w>0){ float a=roundf(X)+g.ox,b=Y+g.oy; float2 q[4]={f2(a,b)/k,f2(a+g.w,b)/k,f2(a,b+g.h)/k,f2(a+g.w,b+g.h)/k}, uv[4]={f2(g.u0,g.v0),f2(g.u1,g.v0),f2(g.u0,g.v1),f2(g.u1,g.v1)}; quad(q,uv,c,c,f4(0,0,0,0),f4(1,0,0,0)); } X+=g.adv+track*k; }
    return w; }
void UI::encode(id<MTLRenderCommandEncoder> e,int ring){ if(v.empty()) return; size_t n=std::min<size_t>(v.size(),60000); memcpy(buf[ring].contents,v.data(),n*sizeof(UIV)); float2 s=f2(W,H); [e setRenderPipelineState:pipe]; [e setVertexBuffer:buf[ring] offset:0 atIndex:0]; [e setVertexBytes:&s length:sizeof s atIndex:1]; [e setFragmentTexture:atlas atIndex:0]; [e setFragmentTexture:pics atIndex:1]; [e setFragmentTexture:art atIndex:2]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:n]; }

#import <CoreText/CoreText.h>
#include "ui.h"
#include "../third_party/stb_image.h"
static float2 f2(float x,float y){ return simd_make_float2(x,y); }
static float4 f4(float x,float y,float z,float w){ return simd_make_float4(x,y,z,w); }
void UI::init(id<MTLDevice> d,const std::string&root){
    dev=d; const char*n[FONTS]={"BlackItalic","BoldItalic","SemiBold","Medium","Black","Bold"};
    for(int i=0;i<FONTS;i++){ NSData*b=[NSData dataWithContentsOfFile:[NSString stringWithFormat:@"%s/assets/fonts/BarlowCondensed-%s.ttf",root.c_str(),n[i]]]; if(!b){ fprintf(stderr,"no font %s\n",n[i]); exit(1);} font[i]=(void*)CTFontManagerCreateFontDescriptorFromData((__bridge CFDataRef)b); }
    MTLTextureDescriptor*t=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm width:2048 height:2048 mipmapped:NO]; atlas=[d newTextureWithDescriptor:t];
    t=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm_sRGB width:1024 height:640 mipmapped:NO]; t.textureType=MTLTextureType2DArray; t.arrayLength=12; pics=[d newTextureWithDescriptor:t];
    for(auto&b:buf) b=[d newBufferWithLength:sizeof(UIV)*60000 options:0];
}
void UI::begin(int ow,int oh){ H=1080; k=oh/H; W=ow/k; v.clear(); }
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
void UI::pic(int s,float x,float y,float w,float h,float r,float4 t,float skew,float u0,float u1){ float sk=skew*h; float2 uv[4]={f2(0,0),f2(1,0),f2(0,1),f2(1,1)}, p[4]; for(int i=0;i<4;i++) p[i]=f2(x+uv[i].x*w+(.5f-uv[i].y)*sk,y+uv[i].y*h); quad(p,uv,t,t,f4(w/2,h/2,r,0),f4(2,s,u0,u1)); }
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
    int p=std::max(6,int(roundf(size*k))); float w=width(s,size,f,track); if(align==1) x-=w/2; if(align==2) x-=w; float X=x*k,Y=roundf(y*k);
    for(auto ch:chars(s)){ const Glyph g=glyph(ch,p,f); if(g.w>0){ float a=roundf(X)+g.ox,b=Y+g.oy; float2 q[4]={f2(a,b)/k,f2(a+g.w,b)/k,f2(a,b+g.h)/k,f2(a+g.w,b+g.h)/k}, uv[4]={f2(g.u0,g.v0),f2(g.u1,g.v0),f2(g.u0,g.v1),f2(g.u1,g.v1)}; quad(q,uv,c,c,f4(0,0,0,0),f4(1,0,0,0)); } X+=g.adv+track*k; }
    return w; }
void UI::encode(id<MTLRenderCommandEncoder> e,int ring){ if(v.empty()) return; size_t n=std::min<size_t>(v.size(),60000); memcpy(buf[ring].contents,v.data(),n*sizeof(UIV)); float2 s=f2(W,H); [e setRenderPipelineState:pipe]; [e setVertexBuffer:buf[ring] offset:0 atIndex:0]; [e setVertexBytes:&s length:sizeof s atIndex:1]; [e setFragmentTexture:atlas atIndex:0]; [e setFragmentTexture:pics atIndex:1]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:n]; }

// The Linux version of paintSigns in src/props.mm (included there): the same signs, painted with linux/paint.h.
#include "paint.h"
static id<MTLTexture> paintSigns(id<MTLDevice> d,id<MTLCommandQueue>,const std::string&root){
    const int S=2048; Canvas c(S,S); const std::string font=root+"/assets/fonts/BarlowCondensed-BlackItalic.ttf"; auto text=[&](const char*s,float x,float y,float size,uint32_t h,float maxw){ const Word w=setType(font,s,size); const float sc=w.wide>maxw?maxw/w.wide:1; c.fill(w.path.moved(sc,1,x-w.wide*sc/2,y),h); };
    c.rect(0xD4140E,0,0,S,256); for(int i=0;i<4;i++)for(int j=0;j<8;j++){ const uint32_t k=(i+j)&1?0x111111:0xF4F1EA; c.rect(k,i*32,j*32,32,32); c.rect(k,S-128+i*32,j*32,32,32); } text(GAME_NAME,S/2,206,232,0xFFFFFF,1640);
    const uint32_t bg[8]={0x141210,0xF4F1EA,0xFF4F00,0x0E3B43,0x3A1F12,0xF2B705,0xF4F1EA,0x141210}, fg[8]={0xF2B705,0xB3200E,0x141210,0xF4F1EA,0xF6D8A8,0x141210,0x141210,0xFF4F00}, sm[8]={0xF4F1EA,0x141210,0xF4F1EA,0xFFB000,0xFF4F00,0xB3200E,0xFF4F00,0xF4F1EA};
    for(int i=0;i<8;i++){ const float x=(i%2)*1024,y=256+(i/2)*256; c.rect(bg[i],x,y,1024,256); c.rect(sm[i],x+24,y+226,976,6); text(ADS[i][0],x+512,y+150,150,fg[i],940); text(ADS[i][1],x+512,y+212,54,sm[i],900); }
    { const float y=1280; c.rect(0xF2C400,0,y,256,256); c.fill({{54,y+24},{122,y+24},{206,y+128},{122,y+232},{54,y+232},{138,y+128}},0x0D0D0D); }
    { const float x=256,y=1280; c.fill({{x+128,y+4},{x+252,y+128},{x+128,y+252},{x+4,y+128}},0xF2C400); c.stroke({{x+128,y+22},{x+234,y+128},{x+128,y+234},{x+22,y+128}},8,true,0x0D0D0D); Path bend{{x+104,y+190},{x+104,y+138}}; for(int k=1;k<=24;k++){ const float t=k/24.f,u=1-t; bend.line[0].push_back({x+104*(u*u*u+3*u*u*t)+146*(3*u*t*t+t*t*t),y+138*u*u*u+104*3*u*u*t+118*3*u*t*t+88*t*t*t}); } c.stroke(bend,20,false,0x0D0D0D); c.fill({{x+146,y+52},{x+176,y+96},{x+116,y+96}},0x0D0D0D); }
    const auto px=c.bytes(); return d->newTexture(MTLPixelFormatRGBA8Unorm_sRGB,S,S,px.data(),S*4,0); }

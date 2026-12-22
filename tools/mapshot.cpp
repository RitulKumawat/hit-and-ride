// Draws a track from above: g++ this with ../src/track.cpp. Used to check the circuits, and as art for the menu.
#include "../src/track.h"
#include "../third_party/stb_image_write.h"
#include <chrono>
#include <cstdio>
int main(int c,char**v){ int k=c>1?atoi(v[1]):0; Track t; auto a=std::chrono::steady_clock::now(); t.build(trackList()[k],"assets/cache",[&](float f,const char*s){ printf("  %4.1f s  %s\n",std::chrono::duration<float>(std::chrono::steady_clock::now()-a).count(),s); });
 const int S=1100; const float W=3600; std::vector<uint8_t> o(S*S*3); for(int j=0;j<S;j++)for(int i=0;i<S;i++){ float x=(i+.5f-S/2)*W/S,z=(S/2-j-.5f)*W/S,h=t.map(x,z),e=3; float gx=(t.map(x+e,z)-t.map(x-e,z))/(2*e),gz=(t.map(x,z+e)-t.map(x,z-e))/(2*e),l=(1-gx*.7f+gz*.7f)/sqrtf(1+gx*gx+gz*gz)/1.35f; l=std::clamp(l,.05f,1.f); float r=.62f,g=.55f,b=.36f; if(h<0){ r=.10f;g=.25f;b=.36f; l=1; } else if(h<3){ r=.8f;g=.72f;b=.55f; } else { float s=sstep(.5f,.9f,sqrtf(gx*gx+gz*gz)); r=lerpf(r,.45f,s);g=lerpf(g,.40f,s);b=lerpf(b,.35f,s); } uint8_t*q=&o[(j*S+i)*3]; q[0]=255*sqrtf(r*l);q[1]=255*sqrtf(g*l);q[2]=255*sqrtf(b*l); }
 for(int i=0;i<t.n;i++) for(int y=-3;y<=3;y++)for(int x=-3;x<=3;x++){ int X=int(S/2+t.p[i].x*S/W)+x,Y=int(S/2-t.p[i].y*S/W)+y; if(X<0||Y<0||X>=S||Y>=S) continue; float f=t.vmax[i]/76; uint8_t*q=&o[(Y*S+X)*3]; if(t.rail[i]&&abs(x)+abs(y)>4){ q[0]=q[1]=q[2]=255; } else { q[0]=uint8_t(255*(1-f*.4f)); q[1]=uint8_t(230*f*f); q[2]=20; } if(i<14){ q[0]=q[1]=q[2]=255; } }
 float T=0; for(int i=0;i<t.n;i++) T+=t.ds/t.vmax[i]; printf("fastest lap on paper %.1f s\n",T); stbi_write_jpg(v[2],S,S,3,o.data(),92); }

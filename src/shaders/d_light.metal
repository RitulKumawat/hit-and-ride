// ================= lighting: one pass over the whole picture
static float shadowAt(float3 w,float3 N,constant Frame&f,depth2d_array<float> S,float ang) {
    float2 cs=float2(cos(ang),sin(ang));
    for(int i=0;i<3;i++){ float tex=(i==0?16.f:i==1?80.f:520.f)/1536; float4 p=f.shadow[i]*float4(w+N*tex*1.6f,1); float2 uv=p.xy*float2(.5,-.5)+.5; if(any(uv<.02f)||any(uv>.98f)||p.z<=0||p.z>=1) continue; float s=0, rad=(i==0?2.1f:i==1?1.3f:1.1f)/1536;
        for(int k=0;k<6;k++){ float r=sqrt((k+.5f)/6), a=k*2.39996f; float2 o=float2(cos(a),sin(a))*r; o=float2(o.x*cs.x-o.y*cs.y,o.x*cs.y+o.y*cs.x); s+=S.sample_compare(smpSh,uv+o*rad,i,p.z+(i==2?.0012f:.0006f)); } return s/6; }
    return 1;
}
static float D(float nh,float a){ float a2=a*a,d=nh*nh*(a2-1)+1; return a2/(PI*d*d); }
static float Vis(float nv,float nl,float a){ float k=a*.5f; return .25f/((nv*(1-k)+k)*(nl*(1-k)+k)); }
static float3 envBRDF(float3 F0,float r,float nv){ float4 c0=float4(-1,-.0275,-.572,.022),c1=float4(1,.0425,1.04,-.04),q=r*c0+c1; float a=min(q.x*q.x,exp2(-9.28f*nv))*q.x+q.y; float2 ab=float2(-1.04,1.04)*a+q.zw; return F0*ab.x+ab.y; }
static float3 envSpec(texture2d<float> E,float3 r,float rough,float rot){ return E.sample(smpSky,dirUV(r,rot),level(rough*5)).rgb; }
static float3 lit(float3 L,float3 col,float3 N,float3 V,float3 diff,float3 F0,float a,float nv,float coat){ float nl=saturate(dot(N,L)); if(nl<=0) return 0; float3 H=normalize(L+V); float nh=saturate(dot(N,H)), fr=pow(1-saturate(dot(V,H)),5.f); float3 F=F0+(1-F0)*fr, c=diff/PI*(1-F)+F*min(D(nh,a)*Vis(nv,max(nl,.02f),a),60.f); if(coat>0) c+=coat*(.04f+.96f*fr)*min(D(nh,.0035f)*Vis(nv,max(nl,.02f),.0035f),900.f); return c*col*nl; }
// reflections of what is already on the screen: walk along the mirror ray until it goes behind something.
// On a rough surface the ray is tipped a little differently at every pixel, and the picture it finds is a blurred one: long soft streaks.
static float4 mirror(float3 w,float3 R,float dist,float nz,float rough,constant Frame&f,depth2d<float> Z,texture2d<float> last,texture2d<float> s1,texture2d<float> s2) {
    float st=.16f+dist*.024f, t=0; const int K=14; for(int i=0;i<K;i++){
        t+=st; float3 q=w+R*(t-st*.6f*nz); float4 c=f.viewProj*float4(q,1); if(c.w<.12f) break; float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(any(uv<0)||any(uv>1)) break; float z=Z.read(uint2(uv*f.inres.xy)), dz=c.w-(z>0?.1f/z:1e6f);
        if(dz>0){ if(dz>st*1.6f+.6f){ st*=1.36f; continue; } float lo=t-st,hi=t; for(int k=0;k<4;k++){ float m=(lo+hi)/2; float4 e=f.viewProj*float4(w+R*m,1); float2 u=e.xy/e.w*float2(.5,-.5)+.5; float zz=Z.read(uint2(saturate(u)*(f.inres.xy-1))); if(e.w>(zz>0?.1f/zz:1e6f)) hi=m; else lo=m; }
            float4 p=f.prevViewProjNJ*float4(w+R*hi,1); float2 h=p.xy/p.w*float2(.5,-.5)+.5, e=smoothstep(0.f,.08f,h)*smoothstep(1.f,.92f,h); float b=saturate((rough-.06f)*9)*saturate(hi/3); float3 c0=last.sample(smpC,h).rgb; if(b>0) c0=b<.5f?mix(c0,s1.sample(smpC,h).rgb,b*2):mix(s1.sample(smpC,h).rgb,s2.sample(smpC,h).rgb,b*2-1); return float4(c0,e.x*e.y*saturate(1.7f-i/9.f)); }
        st*=1.36f; }
    return 0;
}
// air: thin haze everywhere, mist lying in the valleys. Walk along the view ray and ask at every step whether the sun reaches that spot.
static float3 fogColour(float3 vd,float rot,texture2d<float> E,texture2d<float> Ed){ return mix(Ed.sample(smpSky,dirUV(normalize(float3(vd.x,.22,vd.z)),rot),level(0)).rgb,E.sample(smpSky,dirUV(normalize(float3(vd.x,max(vd.y,.05f),vd.z)),rot),level(4)).rgb,.65f); }
kernel void air_walk(uint2 g [[thread_position_in_grid]], constant Frame&f [[buffer(0)]], texture2d<float,access::write> out [[texture(0)]], depth2d<float> Z [[texture(1)]], texture2d<float> hill [[texture(2)]], texture2d<float> land [[texture(3)]], texture2d<float> Nz [[texture(4)]], texture2d<float> E [[texture(5)]], texture2d<float> Ed [[texture(6)]]) {
    uint2 px=min(g*2+uint2(int(f.jitter.z)&1,(int(f.jitter.z)>>1)&1),uint2(f.inres.xy)-1); if(any(float2(g*2)>=f.inres.xy)) return; float z=Z.read(px); float2 nd=float2((px.x+.5f)*f.inres.z*2-1,1-(px.y+.5f)*f.inres.w*2); float4 h=f.invViewProj*float4(nd,max(z,1e-6f),1); float3 w=h.xyz/h.w, vd=normalize(w-f.eye.xyz); float dist=z>0?distance(w,f.eye.xyz):vd.y>0?min(5200.f,420/max(vd.y,.02f)):5200.f;
    if(dist<25){ out.write(float4(0,0,0,1),g); return; }
    float nz=ign(float2(g)+.5f,f.jitter.z), T=1, prev=0, sd=saturate(dot(vd,f.sunSky.xyz)), gg=.78f, ph=(1-gg*gg)/pow(1+gg*gg-2*gg*sd,1.5f)*.0796f+.035f; float3 S=0, amb=mix(Ed.sample(smpSky,float2(.5f,.02f),level(0)).rgb,fogColour(vd,f.sun.w,E,Ed),.6f), sunc=f.sunCol.rgb*(1-f.sunCol.w); const int K=14; dist=min(dist,5200.f);
    for(int i=0;i<K;i++){ float u=(i+1-.95f*nz)/K, t=dist*u*u*sqrt(u), dt=t-prev; prev=t; float3 q=f.eye.xyz+vd*t; float2 uv=mapUV(q.xz,f); float base=landH(land,q.xz,f,6.5f), low=saturate((base+4-q.y)/60+.12f), nf=Nz.sample(smpR,q.xz/930+q.y*.004f+f.eye.w*.0006f,level(1)).r;
        float d=(.00017f*exp(-max(0.f,q.y-20)*.0020f)+.0030f*f.sunSky.w*low*low*smoothstep(.36f,.68f,nf)*smoothstep(60.f,380.f,t))*f.look.y; float lit=smoothstep(-2.f,6.f,q.y-hill.sample(smpC,uv,level(0)).r); float a=1-exp(-d*dt); S+=T*a*(amb+sunc*ph*lit); T*=1-a; }
    out.write(float4(S,T),g);
}
static float4 airHere(float2 uv,float z,constant Frame&f,texture2d<float> Air,depth2d<float> Z){      // of the four half-size dots round this one, trust those at the same distance
    float2 p=uv*f.inres.xy*.5f-.5f, b=floor(p), k=p-b; float4 s=0; float W=0; int2 mx=int2(f.inres.xy*.5f)-1; uint2 o=uint2(int(f.jitter.z)&1,(int(f.jitter.z)>>1)&1); float me=z>0?.1f/z:1e5f;
    for(int i=0;i<4;i++){ int2 d=int2(i&1,i>>1), q=clamp(int2(b)+d,int2(0),mx); float zz=Z.read(uint2(q)*2+o), e=zz>0?.1f/zz:1e5f, w=(d.x?k.x:1-k.x)*(d.y?k.y:1-k.y)*(1/(1e-3f+fabs(e-me)/me))+1e-5f; s+=Air.read(uint2(q))*w; W+=w; } return s/W; }
fragment float4 light_fs(FS v [[stage_in]], constant Frame&f [[buffer(0)]], const device Light*lamps [[buffer(1)]], const device LampCell*cells [[buffer(2)]], constant Light*moving [[buffer(3)]], constant int&nMoving [[buffer(4)]],
    texture2d<float> G0 [[texture(0)]], texture2d<float> G1 [[texture(1)]], texture2d<float> G2 [[texture(2)]], depth2d<float> Z [[texture(3)]], depth2d_array<float> S [[texture(4)]], texture2d<float> sky [[texture(5)]], texture2d<float> E [[texture(6)]], texture2d<float> Ed [[texture(7)]], texture2d<float> hill [[texture(8)]], texture2d<float> last [[texture(9)]], texture2d<float> Air [[texture(10)]], texture2d<float> soft1 [[texture(11)]], texture2d<float> soft2 [[texture(12)]], texture2d<float> Em [[texture(13)]]) {
    uint2 px=uint2(v.pos.xy); float z=Z.read(px); float2 nd=float2(v.uv.x*2-1,1-v.uv.y*2); float rot=f.sun.w, night=f.sunCol.w; float3 L=f.sun.xyz; float4 h=f.invViewProj*float4(nd,max(z,1e-6f),1); float3 w=h.xyz/h.w, V=normalize(f.eye.xyz-w), vd=-V; float sd=saturate(dot(vd,f.sunSky.xyz)); float3 glow=f.sunCol.rgb*(.006f*pow(sd,24.f)+.07f*pow(sd,520.f)); float4 air=airHere(v.uv,z,f,Air,Z);
    if(z==0){ float3 s=min(sky.sample(smpSky,dirUV(vd,rot)*float2(1,1/SKYCUT),level(0)).rgb,60.f)*f.grade.w; s=mix(float3(lum(s)),s,f.fill.y); float warm=pow(sd*.5f+.5f,3.5f)*smoothstep(.75f,.0f,vd.y); s*=mix(float3(1),f.grade.rgb,warm); s=mix(s,fogColour(vd,rot,E,Ed),smoothstep(.05f,-.02f,vd.y)*.7f); if(night>.5f) s+=float3(.105,.066,.054)*exp(-max(vd.y,0.f)*4.5f); float hz=smoothstep(.0f,.16f,vd.y); return float4(s*mix(air.a,1.f,hz*.6f)+air.rgb*(1-.72f*hz)+glow*.7f,1); }
    float4 a4=G0.read(px),n4=G1.read(px),m4=G2.read(px); float3 alb=a4.rgb*a4.rgb, N=normalize(n4.xyz); float rough=n4.w, metal=m4.x, coat=m4.y, trans=m4.z; bool lamp=m4.w>.9f, sea=m4.w>.4f&&!lamp; if(lamp) coat=0; float dist=distance(w,f.eye.xyz), nv=max(dot(N,V),.04f), nl=saturate(dot(N,L)), nz=ign(v.pos.xy,f.jitter.z);
    // corners and creases get less sky: look around in the depth picture
    float occ=0, eyeZ=dot(w-f.eye.xyz,f.fwd.xyz), slack=.010f+eyeZ*(.0012f+f.inres.w*1.3f/max(nv,.03f)); if(dist<110&&!sea){ const int K=7; float3 t=normalize(cross(N,fabs(N.y)<.9f?float3(0,1,0):float3(1,0,0))),b=cross(N,t); for(int i=0;i<K;i++){ float u=(i+nz)/K, an=i*2.39996f+nz*6.283f, y=1-u*.92f, s=sqrt(1-y*y), R=(i&1)?.28f:1.15f; float3 q=w+N*.012f+(t*cos(an)*s+b*sin(an)*s+N*y)*R*(.25f+.75f*fract(u*7.3f+nz)); float4 c=f.viewProj*float4(q,1); float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(any(uv<0)||any(uv>=1)) continue; float zz=Z.read(uint2(uv*f.inres.xy)), dz=c.w-.1f/max(zz,1e-6f); occ+=step(slack,dz)*smoothstep(R*2.2f,R*.6f,dz); } occ*=smoothstep(110.f,60.f,dist)/K; }
    float ao=a4.a*saturate(1-1.15f*occ), sh=0;
    if(night<.99f){ float top=hill.sample(smpC,mapUV(w.xz,f)).r; sh=smoothstep(top-.9f,top+.9f,w.y+.35f); if(sh>0) sh*=shadowAt(w,N,f,S,nz*6.283f);
        if(sh>0&&dist<34&&(nl>0||trans>0)&&!sea){ float len=.10f+dist*.012f; for(int i=1;i<=6;i++){ float3 q=w+N*.006f+L*len*(i-.5f+nz*.5f)/6; float4 c=f.viewProj*float4(q,1); float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(any(uv<0)||any(uv>=1)) break; float dz=c.w-.1f/max(Z.read(uint2(uv*f.inres.xy)),1e-6f); if(dz>.006f+dist*.0008f&&dz<.10f+dist*.01f){ sh*=trans>0?.55f:.12f; break; } } } }
    float3 F0=mix(sea?float3(.02):float3(.04),alb,metal), diff=alb*(1-metal), sun=f.sunCol.rgb*sh; float a=max(rough*rough,.0035f), Fc=coat>0?(.04f+.96f*pow(1-nv,5.f))*coat:0;
    float3 c=diff*Ed.sample(smpSky,dirUV(N,rot)).rgb*ao*f.fill.x; { float l=lum(c); c=mix(float3(l),c,f.fill.z); } if(nl>0&&sh>0) c+=lit(L,sun,N,V,diff,F0,a,nv,coat);
    if(trans>0) c+=sun*alb*trans*(.10f+.9f*pow(saturate(dot(vd,L)),3.f))*.55f*ao;                     // light coming through leaves and grass
    // sky and, on wet or polished flat things, the scene itself
    float3 R=reflect(-V,N); if(sea||N.y>.8f) R.y=fabs(R.y); float so=saturate(pow(nv+ao,exp2(-16*rough-1))-1+ao)*mix(1.f,.55f,saturate(occ*2)); float3 spec=envSpec(E,R,rough,rot); if(!sea&&sh<1) spec*=mix(1.f,.6f+.4f*sh,smoothstep(.5f,.1f,rough)*(1-night));
    if(rough<.55f&&(sea||N.y>.80f)&&(dist<340||(sea&&dist<3000))){ float3 Rm=R; if(!sea&&rough>.07f){ float x1=min(fract(nz*7.13f+.37f),.80f), an=nz*6.283f*5, tn=a*sqrt(x1/(1-x1)); float3 tx=normalize(cross(N,float3(1,0,0))), ty=cross(N,tx), Hh=normalize(N+(tx*cos(an)+ty*sin(an))*tn); Rm=reflect(-V,Hh); if(Rm.y<.02f) Rm=R; } float4 m=mirror(w+N*.012f,Rm,dist,nz,rough,f,Z,last,soft1,soft2); spec=mix(spec,m.rgb,m.a*smoothstep(.55f,.42f,rough)*(sea?1.f:smoothstep(340.f,250.f,dist))); }
    c+=spec*envBRDF(F0,rough,nv)*so; if(coat>0) c=c*(1-Fc)+envSpec(E,reflect(-V,N),.03f,rot)*Fc*so;
    // lamps that stand still (looked up in a grid) and lamps that move
    if(night>0||nMoving>0){
        auto one=[&](Light l){ float3 d=l.posR.xyz-w; float r2=dot(d,d), R2=l.posR.w*l.posR.w; if(r2>=R2) return float3(0); float3 e=d*rsqrt(r2); float at=1-r2/R2; at=at*at/(r2+.6f); if(l.dir.w>.6f){ float k=smoothstep(l.dir.w,1.f,dot(-e,l.dir.xyz)); at*=k*k*(1+3*k*k)*r2/(r2+60); } else if(l.dir.w>-1) at*=smoothstep(l.dir.w,mix(l.dir.w,1.f,.45f),dot(-e,l.dir.xyz)); if(at<=0) return float3(0); return lit(e,l.col.rgb*at,N,V,diff,F0,max(a,.006f),nv,coat*.5f)+(trans>0?l.col.rgb*at*alb*.08f:float3(0)); };
        if(night>0){ int2 cl=int2((w.xz-f.map.xy)/16); if(all(cl>=0)&&all(cl<512)){ LampCell q=cells[cl.y*512+cl.x]; for(int i=0;i<12&&q.id[i]!=65535;i++){ float3 k=one(lamps[q.id[i]])*mix(.35f,1.f,ao); if(max(k.r,k.b)>1e-4f) for(int j=0;j<3;j++) if(f.lampSh[j]==float(q.id[i])&&dist<90){ float4 p=f.shadow[j]*float4(w+N*.025f,1); float2 uv=p.xy/p.w*float2(.5,-.5)+.5; if(p.w>.3f&&all(uv>.01f)&&all(uv<.99f)){ float s=0; for(int t=0;t<6;t++){ float r=sqrt((t+nz)/6)*3.2f/1536, an=t*2.39996f+nz*6.283f; s+=S.sample_compare(smpSh,uv+float2(cos(an),sin(an))*r,j,p.z/p.w*1.008f); } k*=s/6; } } c+=k; } } }
        for(int i=0;i<nMoving;i++) c+=one(moving[i]); }
    if(lamp) c=alb*(.5f+m4.y*40); if(night>.5f) c+=Em.read(px).rgb;
    if(dist>25) c=c*air.a+air.rgb+glow*(1-air.a); return float4(c,1);
}

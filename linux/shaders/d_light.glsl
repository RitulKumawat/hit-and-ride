// ================= lighting: one pass over the whole picture
float shadowAt(float3 w,float3 N,texture2DArray S,float ang){
    float2 cs=float2(cos(ang),sin(ang));
    for(int i=0;i<3;i++){ float tex=(i==0?16.f:i==1?80.f:520.f)/1536; float4 p=mul(FRAME.shadow[i],float4(w+N*tex*1.6f,1)); float2 uv=p.xy*float2(.5,-.5)+.5; if(anyBelow(uv,.02f)||anyAbove(uv,.98f)||p.z<=0||p.z>=1) continue; float s=0, rad=(i==0?2.1f:i==1?1.3f:1.1f)/1536;
        for(int k=0;k<6;k++){ float r=sqrt((k+.5f)/6), a=k*2.39996f; float2 o=float2(cos(a),sin(a))*r; o=float2(o.x*cs.x-o.y*cs.y,o.x*cs.y+o.y*cs.x); s+=shadowTap(S,float3(uv+o*rad,i),p.z+(i==2?.0012f:.0006f)); } return s/6; }
    return 1;
}
float ggx(float nh,float a){ float a2=a*a,d=nh*nh*(a2-1)+1; return a2/(PI*d*d); }
float Vis(float nv,float nl,float a){ float k=a*.5f; return .25f/((nv*(1-k)+k)*(nl*(1-k)+k)); }
float3 envBRDF(float3 F0,float r,float nv){ float4 c0=float4(-1,-.0275,-.572,.022),c1=float4(1,.0425,1.04,-.04),q=r*c0+c1; float a=min(q.x*q.x,exp2(-9.28f*nv))*q.x+q.y; float2 ab=float2(-1.04,1.04)*a+q.zw; return F0*ab.x+ab.y; }
float3 envSpec(texture2D E,float3 r,float rough,float rot){ return textureLod(sampler2D(E,smpSky),dirUV(r,rot),rough*5).rgb; }
float3 litBy(float3 L,float3 col,float3 N,float3 V,float3 diff,float3 F0,float a,float nv,float coat){ float nl=saturate(dot(N,L)); if(nl<=0) return float3(0); float3 H=normalize(L+V); float nh=saturate(dot(N,H)), fr=pow(1-saturate(dot(V,H)),5.f); float3 F=F0+(1-F0)*fr, c=diff/PI*(1-F)+F*min(ggx(nh,a)*Vis(nv,max(nl,.02f),a),60.f); if(coat>0) c+=coat*(.04f+.96f*fr)*min(ggx(nh,.0035f)*Vis(nv,max(nl,.02f),.0035f),900.f); return c*col*nl; }
// reflections of what is already on the screen: walk along the mirror ray until it goes behind something.
// On a rough surface the ray is tipped a little differently at every pixel, and the picture it finds is a blurred one: long soft streaks.
float4 mirror(float3 w,float3 R,float dist,float nz,float rough,texture2D Z,texture2D last,texture2D s1,texture2D s2){
    float st=.16f+dist*.024f, t=0; const int K=14; for(int i=0;i<K;i++){
        t+=st; float3 q=w+R*(t-st*.6f*nz); float4 c=mul(FRAME.viewProj,float4(q,1)); if(c.w<.12f) break; float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(anyBelow(uv,0)||anyAbove(uv,1)) break; float z=texelFetch(Z,ivec2((uint2(uv*FRAME.inres.xy))),0).r, dz=c.w-(z>0?.1f/z:1e6f);
        if(dz>0){ if(dz>st*1.6f+.6f){ st*=1.36f; continue; } float lo=t-st,hi=t; for(int k=0;k<4;k++){ float m=(lo+hi)/2; float4 e=mul(FRAME.viewProj,float4(w+R*m,1)); float2 u=e.xy/e.w*float2(.5,-.5)+.5; float zz=texelFetch(Z,ivec2((uint2(saturate(u)*(FRAME.inres.xy-1)))),0).r; if(e.w>(zz>0?.1f/zz:1e6f)) hi=m; else lo=m; }
            float4 p=mul(FRAME.prevViewProjNJ,float4(w+R*hi,1)); float2 h=p.xy/p.w*float2(.5,-.5)+.5, e=smoothstep(0.f,.08f,h)*smoothstep(1.f,.92f,h); float b=saturate((rough-.06f)*9)*saturate(hi/3); float3 c0=textureLod(sampler2D(last,smpC),h,0).rgb; if(b>0) c0=b<.5f?mix(c0,textureLod(sampler2D(s1,smpC),h,0).rgb,b*2):mix(textureLod(sampler2D(s1,smpC),h,0).rgb,textureLod(sampler2D(s2,smpC),h,0).rgb,b*2-1); return float4(c0,e.x*e.y*saturate(1.7f-i/9.f)); }
        st*=1.36f; }
    if(rough<.30f){ float4 c=mul(FRAME.viewProj,float4(R,0)), p=mul(FRAME.prevViewProjNJ,float4(R,0)); if(c.w>.01f&&p.w>.01f){ float2 uv=c.xy/c.w*float2(.5,-.5)+.5, h=p.xy/p.w*float2(.5,-.5)+.5, e=smoothstep(0.f,.05f,h)*smoothstep(1.f,.95f,h); if(allAbove(uv,0)&&allBelow(uv,1)&&allAbove(e,0)){ float z=texelFetch(Z,ivec2((uint2(uv*FRAME.inres.xy))),0).r, far=z>0?.1f/z:1e6f; return float4(min(textureLod(sampler2D(last,smpC),h,0).rgb,8.f),e.x*e.y*smoothstep(28.f,60.f,far)*smoothstep(.30f,.12f,rough)); } } }
    return float4(0);
}
// air: thin haze everywhere, mist lying in the valleys. Walk along the view ray and ask at every step whether the sun reaches that spot.
float3 fogColour(float3 vd,float rot,texture2D E,texture2D Ed){ return mix(textureLod(sampler2D(Ed,smpSky),dirUV(normalize(float3(vd.x,.22,vd.z)),rot),0).rgb,textureLod(sampler2D(E,smpSky),dirUV(normalize(float3(vd.x,max(vd.y,.05f),vd.z)),rot),4).rgb,.65f); }
float3 skySeen(float3 vd,float most,texture2D sky,texture2D E,texture2D Ed){ float3 s=min(textureLod(sampler2D(sky,smpSky),dirUV(vd,FRAME.sun.w)*float2(1,1/SKYCUT),0).rgb,most)*FRAME.grade.w; s=mix((float3(lum(s))),s,FRAME.fill.y); const float cs=dot(vd,FRAME.sunSky.xyz)*.5f+.5f, low=smoothstep(.75f,.0f,vd.y), warm=pow(cs,8.f)*low; s*=mix((float3(1)),FRAME.grade.rgb,mix(warm,pow(cs,3.5f)*low,.25f));
    { const float gold=saturate((FRAME.grade.r-FRAME.grade.b)*1.35f)*warm, l=lum(s), k=.55f; if(l>k&&gold>0){ const float q=(k+(l-k)/(1+(l-k)*.62f))/l; s=mix(s,s*q*mix((float3(1)),float3(1.14f,.86f,.58f),smoothstep(k,3.f,l)),gold); } }          // a low sun: bright cloud keeps its colour instead of turning white
    s=mix(s,fogColour(vd,FRAME.sun.w,E,Ed),smoothstep(.05f,-.02f,vd.y)*.7f); if(FRAME.sunCol.w>.5f) s+=float3(.105,.066,.054)*exp(-max(vd.y,0.f)*4.5f); return s; }
#ifdef E_air_walk
void air_walk(uint3 tid_){  uint2 g=tid_.xy;
    uint2 px=min(g*2+uint2(int(FRAME.jitter.z)&1,(int(FRAME.jitter.z)>>1)&1),(uint2(FRAME.inres.xy))-1); if(any(greaterThanEqual(float2(g*2),FRAME.inres.xy))) return; float z=texelFetch(TEX(1),ivec2(px),0).r; float2 nd=float2((px.x+.5f)*FRAME.inres.z*2-1,1-(px.y+.5f)*FRAME.inres.w*2); float4 h=mul(FRAME.invViewProj,float4(nd,max(z,1e-6f),1)); float3 w=h.xyz/h.w, vd=normalize(w-FRAME.eye.xyz); float dist=z>0?distance(w,FRAME.eye.xyz):vd.y>0?min(5200.f,420/max(vd.y,.02f)):5200.f;
    if(dist<25){ imageStore(IMG(0),int2(g),float4(0,0,0,1)); return; }
    float nz=ign((float2(g))+.5f,FRAME.jitter.z), T=1, prev=0, sd=saturate(dot(vd,FRAME.sunSky.xyz)), gg=.60f, ph=(1-gg*gg)/pow(1+gg*gg-2*gg*sd,1.5f)*.0796f+.035f; float3 S=float3(0), amb=mix(textureLod(sampler2D(TEX(6),smpSky),float2(.5f,.02f),0).rgb,fogColour(vd,FRAME.sun.w,TEX(5),TEX(6)),.6f), sunc=FRAME.sunCol.rgb*(1-FRAME.sunCol.w); const int K=14; dist=min(dist,5200.f);
    for(int i=0;i<K;i++){ float u=(i+1-.95f*nz)/K, t=dist*u*u*sqrt(u), dt=t-prev; prev=t; float3 q=FRAME.eye.xyz+vd*t; float2 uv=mapUV(q.xz); float base=landH(TEX(3),q.xz,6.5f), low=saturate((base+4-q.y)/60+.12f), nf=textureLod(sampler2D(TEX(4),smpR),q.xz/930+q.y*.004f+FRAME.eye.w*.0006f,1).r;
        float d=(.00017f*exp(-max(0.f,q.y-20)*.0020f)+.0030f*FRAME.sunSky.w*low*low*smoothstep(.36f,.68f,nf)*smoothstep(60.f,380.f,t))*FRAME.look.y; float lit=smoothstep(-2.f,6.f,q.y-textureLod(sampler2D(TEX(2),smpC),uv,0).r); float a=1-exp(-d*dt); S+=T*a*(amb+sunc*ph*lit); T*=1-a; }
    imageStore(IMG(0),int2(g),float4(S,T));
}
layout(local_size_x=8,local_size_y=8) in;
void main(){ air_walk(gl_GlobalInvocationID); }
#endif
float4 airHere(float2 uv,float z,texture2D Air,texture2D Z){      // of the four half-size dots round this one, trust those at the same distance
    float2 p=uv*FRAME.inres.xy*.5f-.5f, b=floor(p), k=p-b; float4 s=float4(0); float W=0; int2 mx=(int2(FRAME.inres.xy*.5f))-1; uint2 o=uint2(int(FRAME.jitter.z)&1,(int(FRAME.jitter.z)>>1)&1); float me=z>0?.1f/z:1e5f;
    for(int i=0;i<4;i++){ int2 d=int2(i&1,i>>1), q=clamp((int2(b))+d,(int2(0)),mx); float zz=texelFetch(Z,ivec2((uint2(q))*2+o),0).r, e=zz>0?.1f/zz:1e5f, w=(d.x!=0?k.x:1-k.x)*(d.y!=0?k.y:1-k.y)*(1/(1e-3f+fabs(e-me)/me))+1e-5f; s+=texelFetch(Air,ivec2((uint2(q))),0)*w; W+=w; } return s/W; }
float3 oneLamp(Light l,float3 w,float3 N,float3 V,float3 diff,float3 F0,float3 alb,float a,float nv,float coat,float trans){ float3 d=l.posR.xyz-w; float r2=dot(d,d), R2=l.posR.w*l.posR.w; if(r2>=R2) return (float3(0)); float3 e=d*rsqrt(r2); float at=1-r2/R2; at=at*at/(r2+.6f); if(l.dir.w>.6f){ float k=smoothstep(l.dir.w,1.f,dot(-e,l.dir.xyz)); at*=k*k*(1+3*k*k)*r2/(r2+260)*1.12f; } else if(l.dir.w>-1) at*=smoothstep(l.dir.w,mix(l.dir.w,1.f,.45f),dot(-e,l.dir.xyz)); if(at<=0) return (float3(0)); return litBy(e,l.col.rgb*at,N,V,diff,F0,max(a,.006f),nv,coat*.5f)+(trans>0?l.col.rgb*at*alb*.08f:(float3(0))); }
// the lamp that has a shadow picture is found without a loop: the Adreno compiler gives up on a loop in a loop there
#ifdef E_light_fs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C3_ { Light moving_[24]; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C4_ { int nMoving_; };
float4 light_fs(FS v){ const int nMoving=C4_(SB(4)).nMoving_;
    uint2 px=(uint2(v.pos.xy)); float z=texelFetch(TEX(3),ivec2(px),0).r; float2 nd=float2(v.uv.x*2-1,1-v.uv.y*2); float rot=FRAME.sun.w, night=FRAME.sunCol.w; float3 L=FRAME.sun.xyz; float4 h=mul(FRAME.invViewProj,float4(nd,max(z,1e-6f),1)); float3 w=h.xyz/h.w, V=normalize(FRAME.eye.xyz-w), vd=-V; float sd=saturate(dot(vd,FRAME.sunSky.xyz)); float3 glow=FRAME.sunCol.rgb*(.006f*pow(sd,24.f)+.07f*pow(sd,520.f)); const float off=max(0.f,1-sd)*2, disc=(5.f*exp(-off/.00011f)+.16f*exp(-off/.0022f))*(1-night); /* off = the angle to the sun, squared */ float4 air=airHere(v.uv,z,TEX(10),TEX(3));
    if(FRAME.art.x==1){ float3 a=texelFetch(TEX(0),ivec2(px),0).rgb; bool ours=a.r>.97f&&a.g<.35f&&a.b<.05f; return float4(z==0?(float3(1)):mix(ours?float3(1,.075f,0):(float3(.006f)),(float3(1)),smoothstep(12.f,ours?500.f:300.f,.1f/z)*.93f),1); }
    if(z==0&&(FRAME.art.x==3||FRAME.art.x==4)) return float4((float3(.9f))/max(FRAME.look.z,.05f),1);
    if(z==0){ float3 s=skySeen(vd,60,TEX(5),TEX(6),TEX(7)); float hz=smoothstep(.0f,.16f,vd.y); return float4(s*mix(air.a,1.f,hz*.6f)+air.rgb*(1-.72f*hz)+glow*.7f+FRAME.sunCol.rgb*disc,1); }
    float4 a4=texelFetch(TEX(0),ivec2(px),0),n4=texelFetch(TEX(1),ivec2(px),0),m4=texelFetch(TEX(2),ivec2(px),0); float3 alb=a4.rgb*a4.rgb, N=normalize(n4.xyz); float rough=n4.w, metal=m4.x, coat=m4.y, trans=m4.z; if(FRAME.art.x==3&&m4.w<=.9f){ alb=(float3(.36f)); rough=.85f; metal=0; coat=0; trans=0; } if(FRAME.art.x==4) return float4(alb*2.2f/max(FRAME.look.z,.05f),1); bool lamp=m4.w>.9f, sea=m4.w>.4f&&!lamp; if(lamp) coat=0; float dist=distance(w,FRAME.eye.xyz), nv=max(dot(N,V),.04f), nl=saturate(dot(N,L)), nz=ign(v.pos.xy,FRAME.jitter.z);
    // corners and creases get less TEX(5): look around in the depth picture
    float occ=0, eyeZ=dot(w-FRAME.eye.xyz,FRAME.fwd.xyz), slack=.010f+eyeZ*(.0012f+FRAME.inres.w*1.3f/max(nv,.03f)); if(dist<110&&!sea){ const int K=7; float3 t=normalize(cross(N,fabs(N.y)<.9f?float3(0,1,0):float3(1,0,0))),b=cross(N,t); for(int i=0;i<K;i++){ float u=(i+nz)/K, an=i*2.39996f+nz*6.283f, y=1-u*.92f, s=sqrt(1-y*y), R=(i&1)!=0?.28f:1.15f; float3 q=w+N*.012f+(t*cos(an)*s+b*sin(an)*s+N*y)*R*(.25f+.75f*fract(u*7.3f+nz)); float4 c=mul(FRAME.viewProj,float4(q,1)); float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(anyBelow(uv,0)||anyAboveEq(uv,1)) continue; float zz=texelFetch(TEX(3),ivec2((uint2(uv*FRAME.inres.xy))),0).r, dz=c.w-.1f/max(zz,1e-6f); occ+=step(slack,dz)*smoothstep(R*2.2f,R*.6f,dz); } occ*=smoothstep(110.f,60.f,dist)/K; }
    float ao=a4.a*saturate(1-1.15f*occ), sh=0; if(FRAME.art.x==5) return float4(alb*textureLod(sampler2D(TEX(7),smpSky),dirUV(float3(0,1,0),rot),0).rgb*1.25f,1);
    if(night<.99f){ float top=textureLod(sampler2D(TEX(8),smpC),mapUV(w.xz),0).r; sh=smoothstep(top-.9f,top+.9f,w.y+.35f); if(sh>0) sh*=shadowAt(w,N,TEXA(4),nz*6.283f);
        if(sh>0&&dist<34&&(nl>0||trans>0)&&!sea){ float len=.10f+dist*.012f; for(int i=1;i<=6;i++){ float3 q=w+N*.006f+L*len*(i-.5f+nz*.5f)/6; float4 c=mul(FRAME.viewProj,float4(q,1)); float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(anyBelow(uv,0)||anyAboveEq(uv,1)) break; float dz=c.w-.1f/max(texelFetch(TEX(3),ivec2((uint2(uv*FRAME.inres.xy))),0).r,1e-6f); if(dz>.006f+dist*.0008f+dist*.0045f*(1-nl)*(1-nl)&&dz<.10f+dist*.01f){ sh*=mix(trans>0?.55f:.12f,1.f,smoothstep(15.f,33.f,dist)); break; } } } }
    float3 F0=mix(sea?(float3(.02)):(float3(.04)),alb,metal), diff=alb*(1-metal), sun=FRAME.sunCol.rgb*sh; float a=max(rough*rough,.0035f), Fc=coat>0?(.04f+.96f*pow(1-nv,5.f))*coat:0;
    float3 c=diff*textureLod(sampler2D(TEX(7),smpSky),dirUV(N,rot),0).rgb*ao*FRAME.fill.x; { float l=lum(c); c=mix((float3(l)),c,FRAME.fill.z); } if(nl>0&&sh>0) c+=litBy(L,sun,N,V,diff,F0,a,nv,coat);
    // the sunlit ground throws light back up: it brightens whatever looks down or sideways
    if(night<.5f&&!sea){ const float b=FRAME.roadc.z; const float3 soil=b==DESERT?float3(.44,.25,.13):b==ALPINE?mix(float3(.09,.10,.05),float3(.62,.66,.74),smoothstep(118.f,150.f,w.y)):float3(.17,.14,.08); const float open=smoothstep(textureLod(sampler2D(TEX(8),smpC),mapUV(w.xz),0).r-1,textureLod(sampler2D(TEX(8),smpC),mapUV(w.xz),0).r+1,w.y+.35f); c+=diff*FRAME.sunCol.rgb*soil*L.y*(.5f-.5f*N.y)*(.20f+.55f*open)*ao; }
    if(trans>0) c+=sun*alb*trans*(.10f+.9f*pow(saturate(dot(vd,L)),3.f))*.55f*ao;                     // light coming through leaves and grass
    // TEX(5) and, on wet or polished flat things, the scene itself
    float3 R=reflect(-V,N); if(sea||N.y>.8f) R.y=fabs(R.y); float so=saturate(pow(nv+ao,exp2(-16*rough-1))-1+ao)*mix(1.f,.55f,saturate(occ*2)); float3 spec=envSpec(TEX(6),R,rough,rot); if(!sea&&rough<.30f&&N.y>.8f) spec=mix(spec,skySeen(R,6,TEX(5),TEX(6),TEX(7)),smoothstep(.30f,.12f,rough)); else if(!sea&&sh<1) spec*=mix(1.f,.6f+.4f*sh,smoothstep(.5f,.1f,rough)*(1-night));
    if(rough<.55f&&(sea||N.y>.80f)&&(dist<340||(sea&&dist<3000))){ float3 Rm=R; if(!sea&&rough>.07f){ float x1=min(fract(nz*7.13f+.37f),.80f), an=nz*6.283f*5, tn=a*sqrt(x1/(1-x1)); float3 tx=normalize(cross(N,float3(1,0,0))), ty=cross(N,tx), Hh=normalize(N+(tx*cos(an)+ty*sin(an))*tn); Rm=reflect(-V,Hh); if(Rm.y<.02f) Rm=R; } float4 m=mirror(w+N*.012f,Rm,dist,nz,rough,TEX(3),TEX(9),TEX(11),TEX(12)); spec=mix(spec,m.rgb,m.a*smoothstep(.55f,.42f,rough)*(sea?1.f:smoothstep(340.f,250.f,dist))); }
    c+=spec*envBRDF(F0,rough,nv)*so; if(coat>0) c=c*(1-Fc)+envSpec(TEX(6),reflect(-V,N),.03f,rot)*Fc*so;
    // lamps that stand still (looked up in a grid) and lamps that move
    if(night>0||nMoving>0){
        if(night>0){ int2 cl=(int2((w.xz-FRAME.map.xy)/16)); if(allAboveEq(cl,0)&&allBelow(cl,512)){ LampCell q=CellR(SB(2)).v[cl.y*512+cl.x]; for(int i=0;i<12&&lampId(q,i)!=65535;i++){ float3 k=oneLamp(LightR(SB(1)).v[lampId(q,i)],w,N,V,diff,F0,alb,a,nv,coat,trans)*mix(.35f,1.f,ao); if(max(k.r,k.b)>1e-4f) { const float id_=float(lampId(q,i)); const int j=FRAME.lampSh[0]==id_?0:FRAME.lampSh[1]==id_?1:FRAME.lampSh[2]==id_?2:-1; if(j>=0&&dist<90){ float4 p=mul(FRAME.shadow[j],float4(w+N*.025f,1)); float2 uv=p.xy/p.w*float2(.5,-.5)+.5; if(p.w>.3f&&allAbove(uv,.01f)&&allBelow(uv,.99f)){ float s=0; for(int t=0;t<6;t++){ float r=sqrt((t+nz)/6)*3.2f/1536, an=t*2.39996f+nz*6.283f; s+=shadowTap(TEXA(4),float3(uv+float2(cos(an),sin(an))*r,j),p.z/p.w*1.008f); } k*=s/6; } } } c+=k; } } }
        for(int i=0;i<nMoving;i++) c+=oneLamp(C3_(SB(3)).moving_[i],w,N,V,diff,F0,alb,a,nv,coat,trans); }
    if(lamp) c=alb*(.5f+m4.y*40); if(night>.5f) c+=texelFetch(TEX(13),ivec2(px),0).rgb;
    if(dist>25) c=c*air.a+air.rgb+glow*(1-air.a); return float4(c,1);
}
layout(location=0) in float2 i_uv; layout(location=0) out float4 c0;
void main(){ FS v; v.pos=gl_FragCoord; v.uv=i_uv; c0=light_fs(v); }
#endif

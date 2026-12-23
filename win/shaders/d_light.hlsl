// ================= lighting: one pass over the whole picture
float shadowAt(float3 w,float3 N,Texture2DArray<float> S,float ang){
    float2 cs=float2(cos(ang),sin(ang));
    [loop] for(int i=0;i<3;i++){ float tex=(i==0?16.f:i==1?80.f:520.f)/1536; float4 p=mul(f.shadow[i],float4(w+N*tex*1.6f,1)); float2 uv=p.xy*float2(.5,-.5)+.5; if(any(uv<.02f)||any(uv>.98f)||p.z<=0||p.z>=1) continue; float s=0, rad=(i==0?2.1f:i==1?1.3f:1.1f)/1536;
        [loop] for(int k=0;k<6;k++){ float r=sqrt((k+.5f)/6), a=k*2.39996f; float2 o=float2(cos(a),sin(a))*r; o=float2(o.x*cs.x-o.y*cs.y,o.x*cs.y+o.y*cs.x); s+=S.SampleCmpLevelZero(smpSh,float3(uv+o*rad,i),p.z+(i==2?.0012f:.0006f)); } return s/6; }
    return 1;
}
float ggx(float nh,float a){ float a2=a*a,d=nh*nh*(a2-1)+1; return a2/(PI*d*d); }
float Vis(float nv,float nl,float a){ float k=a*.5f; return .25f/((nv*(1-k)+k)*(nl*(1-k)+k)); }
float3 envBRDF(float3 F0,float r,float nv){ float4 c0=float4(-1,-.0275,-.572,.022),c1=float4(1,.0425,1.04,-.04),q=r*c0+c1; float a=min(q.x*q.x,exp2(-9.28f*nv))*q.x+q.y; float2 ab=float2(-1.04,1.04)*a+q.zw; return F0*ab.x+ab.y; }
float3 envSpec(Texture2D<float4> E,float3 r,float rough,float rot){ return E.SampleLevel(smpSky,dirUV(r,rot),rough*5).rgb; }
float3 litBy(float3 L,float3 col,float3 N,float3 V,float3 diff,float3 F0,float a,float nv,float coat){ float nl=saturate(dot(N,L)); if(nl<=0) return 0; float3 H=normalize(L+V); float nh=saturate(dot(N,H)), fr=pow(1-saturate(dot(V,H)),5.f); float3 F=F0+(1-F0)*fr, c=diff/PI*(1-F)+F*min(ggx(nh,a)*Vis(nv,max(nl,.02f),a),60.f); if(coat>0) c+=coat*(.04f+.96f*fr)*min(ggx(nh,.0035f)*Vis(nv,max(nl,.02f),.0035f),900.f); return c*col*nl; }
// reflections of what is already on the screen: walk along the mirror ray until it goes behind something.
// On a rough surface the ray is tipped a little differently at every pixel, and the picture it finds is a blurred one: long soft streaks.
float4 mirror(float3 w,float3 R,float dist,float nz,float rough,Texture2D<float> Z,Texture2D<float4> last,Texture2D<float4> s1,Texture2D<float4> s2){
    float st=.16f+dist*.024f, t=0; const int K=14; [loop] for(int i=0;i<K;i++){
        t+=st; float3 q=w+R*(t-st*.6f*nz); float4 c=mul(f.viewProj,float4(q,1)); if(c.w<.12f) break; float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(any(uv<0)||any(uv>1)) break; float z=Z.Load(int3(((uint2)(uv*f.inres.xy)),0)), dz=c.w-(z>0?.1f/z:1e6f);
        if(dz>0){ if(dz>st*1.6f+.6f){ st*=1.36f; continue; } float lo=t-st,hi=t; [loop] for(int k=0;k<4;k++){ float m=(lo+hi)/2; float4 e=mul(f.viewProj,float4(w+R*m,1)); float2 u=e.xy/e.w*float2(.5,-.5)+.5; float zz=Z.Load(int3(((uint2)(saturate(u)*(f.inres.xy-1))),0)); if(e.w>(zz>0?.1f/zz:1e6f)) hi=m; else lo=m; }
            float4 p=mul(f.prevViewProjNJ,float4(w+R*hi,1)); float2 h=p.xy/p.w*float2(.5,-.5)+.5, e=smoothstep(0.f,.08f,h)*smoothstep(1.f,.92f,h); float b=saturate((rough-.06f)*9)*saturate(hi/3); float3 c0=last.SampleLevel(smpC,h,0).rgb; if(b>0) c0=b<.5f?mix(c0,s1.SampleLevel(smpC,h,0).rgb,b*2):mix(s1.SampleLevel(smpC,h,0).rgb,s2.SampleLevel(smpC,h,0).rgb,b*2-1); return float4(c0,e.x*e.y*saturate(1.7f-i/9.f)); }
        st*=1.36f; }
    if(rough<.30f){ float4 c=mul(f.viewProj,float4(R,0)), p=mul(f.prevViewProjNJ,float4(R,0)); if(c.w>.01f&&p.w>.01f){ float2 uv=c.xy/c.w*float2(.5,-.5)+.5, h=p.xy/p.w*float2(.5,-.5)+.5, e=smoothstep(0.f,.05f,h)*smoothstep(1.f,.95f,h); if(all(uv>0)&&all(uv<1)&&all(e>0)){ float z=Z.Load(int3(((uint2)(uv*f.inres.xy)),0)), far=z>0?.1f/z:1e6f; return float4(min(last.SampleLevel(smpC,h,0).rgb,8.f),e.x*e.y*smoothstep(28.f,60.f,far)*smoothstep(.30f,.12f,rough)); } } }
    return 0;
}
// air: thin haze everywhere, mist lying in the valleys. Walk along the view ray and ask at every step whether the sun reaches that spot.
float3 fogColour(float3 vd,float rot,Texture2D<float4> E,Texture2D<float4> Ed){ return mix(Ed.SampleLevel(smpSky,dirUV(normalize(float3(vd.x,.22,vd.z)),rot),0).rgb,E.SampleLevel(smpSky,dirUV(normalize(float3(vd.x,max(vd.y,.05f),vd.z)),rot),4).rgb,.65f); }
float3 skySeen(float3 vd,float most,Texture2D<float4> sky,Texture2D<float4> E,Texture2D<float4> Ed){ float3 s=min(sky.SampleLevel(smpSky,dirUV(vd,f.sun.w)*float2(1,1/SKYCUT),0).rgb,most)*f.grade.w; s=mix(((float3)(lum(s))),s,f.fill.y); const float cs=dot(vd,f.sunSky.xyz)*.5f+.5f, low=smoothstep(.75f,.0f,vd.y), warm=pow(cs,8.f)*low; s*=mix(((float3)(1)),f.grade.rgb,mix(warm,pow(cs,3.5f)*low,.25f));
    { const float gold=saturate((f.grade.r-f.grade.b)*1.35f)*warm, l=lum(s), k=.55f; if(l>k&&gold>0){ const float q=(k+(l-k)/(1+(l-k)*.62f))/l; s=mix(s,s*q*mix(((float3)(1)),float3(1.14f,.86f,.58f),smoothstep(k,3.f,l)),gold); } }          // a low sun: bright cloud keeps its colour instead of turning white
    s=mix(s,fogColour(vd,f.sun.w,E,Ed),smoothstep(.05f,-.02f,vd.y)*.7f); if(f.sunCol.w>.5f) s+=float3(.105,.066,.054)*exp(-max(vd.y,0.f)*4.5f); return s; }
#ifdef E_air_walk
RWTexture2D<float4> outT:register(u0);
Texture2D<float> Z:register(t1);
Texture2D<float4> hill:register(t2);
Texture2D<float4> land:register(t3);
Texture2D<float4> Nz:register(t4);
Texture2D<float4> E:register(t5);
Texture2D<float4> Ed:register(t6);
[numthreads(8,8,1)]
void air_walk(uint3 tid_:SV_DispatchThreadID){ uint2 g=tid_.xy; 
    uint2 px=min(g*2+uint2(int(f.jitter.z)&1,(int(f.jitter.z)>>1)&1),((uint2)(f.inres.xy))-1); if(any(((float2)(g*2))>=f.inres.xy)) return; float z=Z.Load(int3(px,0)); float2 nd=float2((px.x+.5f)*f.inres.z*2-1,1-(px.y+.5f)*f.inres.w*2); float4 h=mul(f.invViewProj,float4(nd,max(z,1e-6f),1)); float3 w=h.xyz/h.w, vd=normalize(w-f.eye.xyz); float dist=z>0?distance(w,f.eye.xyz):vd.y>0?min(5200.f,420/max(vd.y,.02f)):5200.f;
    if(dist<25){ outT[g]=float4(0,0,0,1); return; }
    float nz=ign(((float2)(g))+.5f,f.jitter.z), T=1, prev=0, sd=saturate(dot(vd,f.sunSky.xyz)), gg=.60f, ph=(1-gg*gg)/pow(1+gg*gg-2*gg*sd,1.5f)*.0796f+.035f; float3 S=0, amb=mix(Ed.SampleLevel(smpSky,float2(.5f,.02f),0).rgb,fogColour(vd,f.sun.w,E,Ed),.6f), sunc=f.sunCol.rgb*(1-f.sunCol.w); const int K=14; dist=min(dist,5200.f);
    [loop] for(int i=0;i<K;i++){ float u=(i+1-.95f*nz)/K, t=dist*u*u*sqrt(u), dt=t-prev; prev=t; float3 q=f.eye.xyz+vd*t; float2 uv=mapUV(q.xz); float base=landH(land,q.xz,6.5f), low=saturate((base+4-q.y)/60+.12f), nf=Nz.SampleLevel(smpR,q.xz/930+q.y*.004f+f.eye.w*.0006f,1).r;
        float d=(.00017f*exp(-max(0.f,q.y-20)*.0020f)+.0030f*f.sunSky.w*low*low*smoothstep(.36f,.68f,nf)*smoothstep(60.f,380.f,t))*f.look.y; float lit=smoothstep(-2.f,6.f,q.y-hill.SampleLevel(smpC,uv,0).r); float a=1-exp(-d*dt); S+=T*a*(amb+sunc*ph*lit); T*=1-a; }
    outT[g]=float4(S,T);
}
#endif
float4 airHere(float2 uv,float z,Texture2D<float4> Air,Texture2D<float> Z){      // of the four half-size dots round this one, trust those at the same distance
    float2 p=uv*f.inres.xy*.5f-.5f, b=floor(p), k=p-b; float4 s=0; float W=0; int2 mx=((int2)(f.inres.xy*.5f))-1; uint2 o=uint2(int(f.jitter.z)&1,(int(f.jitter.z)>>1)&1); float me=z>0?.1f/z:1e5f;
    [loop] for(int i=0;i<4;i++){ int2 d=int2(i&1,i>>1), q=clamp(((int2)(b))+d,((int2)(0)),mx); float zz=Z.Load(int3(((uint2)(q))*2+o,0)), e=zz>0?.1f/zz:1e5f, w=(d.x?k.x:1-k.x)*(d.y?k.y:1-k.y)*(1/(1e-3f+fabs(e-me)/me))+1e-5f; s+=Air.Load(int3(((uint2)(q)),0))*w; W+=w; } return s/W; }
float3 oneLamp(Light l,float3 w,float3 N,float3 V,float3 diff,float3 F0,float3 alb,float a,float nv,float coat,float trans){ float3 d=l.posR.xyz-w; float r2=dot(d,d), R2=l.posR.w*l.posR.w; if(r2>=R2) return ((float3)(0)); float3 e=d*rsqrt(r2); float at=1-r2/R2; at=at*at/(r2+.6f); if(l.dir.w>.6f){ float k=smoothstep(l.dir.w,1.f,dot(-e,l.dir.xyz)); at*=k*k*(1+3*k*k)*r2/(r2+260)*1.12f; } else if(l.dir.w>-1) at*=smoothstep(l.dir.w,mix(l.dir.w,1.f,.45f),dot(-e,l.dir.xyz)); if(at<=0) return ((float3)(0)); return litBy(e,l.col.rgb*at,N,V,diff,F0,max(a,.006f),nv,coat*.5f)+(trans>0?l.col.rgb*at*alb*.08f:((float3)(0))); }
#ifdef E_light_fs
StructuredBuffer<Light> lamps:register(t33);
StructuredBuffer<LampCell> cells:register(t34);
cbuffer cb3:register(b3){ Light moving[24]; }
cbuffer cb4:register(b4){ int nMoving; }
Texture2D<float4> G0:register(t0);
Texture2D<float4> G1:register(t1);
Texture2D<float4> G2:register(t2);
Texture2D<float> Z:register(t3);
Texture2DArray<float> S:register(t4);
Texture2D<float4> sky:register(t5);
Texture2D<float4> E:register(t6);
Texture2D<float4> Ed:register(t7);
Texture2D<float4> hill:register(t8);
Texture2D<float4> last:register(t9);
Texture2D<float4> Air:register(t10);
Texture2D<float4> soft1:register(t11);
Texture2D<float4> soft2:register(t12);
Texture2D<float4> Em:register(t13);
float4 light_fs(FS v):SV_Target0{ 
    uint2 px=((uint2)(v.pos.xy)); float z=Z.Load(int3(px,0)); float2 nd=float2(v.uv.x*2-1,1-v.uv.y*2); float rot=f.sun.w, night=f.sunCol.w; float3 L=f.sun.xyz; float4 h=mul(f.invViewProj,float4(nd,max(z,1e-6f),1)); float3 w=h.xyz/h.w, V=normalize(f.eye.xyz-w), vd=-V; float sd=saturate(dot(vd,f.sunSky.xyz)); float3 glow=f.sunCol.rgb*(.006f*pow(sd,24.f)+.07f*pow(sd,520.f)); const float off=max(0.f,1-sd)*2, disc=(5.f*exp(-off/.00011f)+.16f*exp(-off/.0022f))*(1-night); /* off = the angle to the sun, squared */ float4 air=airHere(v.uv,z,Air,Z);
    if(f.art.x==1){ float3 a=G0.Load(int3(px,0)).rgb; bool ours=a.r>.97f&&a.g<.35f&&a.b<.05f; return float4(z==0?((float3)(1)):mix(ours?float3(1,.075f,0):((float3)(.006f)),((float3)(1)),smoothstep(12.f,ours?500.f:300.f,.1f/z)*.93f),1); }
    if(z==0&&(f.art.x==3||f.art.x==4)) return float4(((float3)(.9f))/max(f.look.z,.05f),1);
    if(z==0){ float3 s=skySeen(vd,60,sky,E,Ed); float hz=smoothstep(.0f,.16f,vd.y); return float4(s*mix(air.a,1.f,hz*.6f)+air.rgb*(1-.72f*hz)+glow*.7f+f.sunCol.rgb*disc,1); }
    float4 a4=G0.Load(int3(px,0)),n4=G1.Load(int3(px,0)),m4=G2.Load(int3(px,0)); float3 alb=a4.rgb*a4.rgb, N=normalize(n4.xyz); float rough=n4.w, metal=m4.x, coat=m4.y, trans=m4.z; if(f.art.x==3&&m4.w<=.9f){ alb=((float3)(.36f)); rough=.85f; metal=0; coat=0; trans=0; } if(f.art.x==4) return float4(alb*2.2f/max(f.look.z,.05f),1); bool lamp=m4.w>.9f, sea=m4.w>.4f&&!lamp; if(lamp) coat=0; float dist=distance(w,f.eye.xyz), nv=max(dot(N,V),.04f), nl=saturate(dot(N,L)), nz=ign(v.pos.xy,f.jitter.z);
    // corners and creases get less sky: look around in the depth picture
    float occ=0, eyeZ=dot(w-f.eye.xyz,f.fwd.xyz), slack=.010f+eyeZ*(.0012f+f.inres.w*1.3f/max(nv,.03f)); if(dist<110&&!sea){ const int K=7; float3 t=normalize(cross(N,fabs(N.y)<.9f?float3(0,1,0):float3(1,0,0))),b=cross(N,t); [loop] for(int i=0;i<K;i++){ float u=(i+nz)/K, an=i*2.39996f+nz*6.283f, y=1-u*.92f, s=sqrt(1-y*y), R=(i&1)?.28f:1.15f; float3 q=w+N*.012f+(t*cos(an)*s+b*sin(an)*s+N*y)*R*(.25f+.75f*fract(u*7.3f+nz)); float4 c=mul(f.viewProj,float4(q,1)); float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(any(uv<0)||any(uv>=1)) continue; float zz=Z.Load(int3(((uint2)(uv*f.inres.xy)),0)), dz=c.w-.1f/max(zz,1e-6f); occ+=step(slack,dz)*smoothstep(R*2.2f,R*.6f,dz); } occ*=smoothstep(110.f,60.f,dist)/K; }
    float ao=a4.a*saturate(1-1.15f*occ), sh=0; if(f.art.x==5) return float4(alb*Ed.SampleLevel(smpSky,dirUV(float3(0,1,0),rot),0).rgb*1.25f,1);
    if(night<.99f){ float top=hill.SampleLevel(smpC,mapUV(w.xz),0).r; sh=smoothstep(top-.9f,top+.9f,w.y+.35f); if(sh>0) sh*=shadowAt(w,N,S,nz*6.283f);
        if(sh>0&&dist<34&&(nl>0||trans>0)&&!sea){ float len=.10f+dist*.012f; [loop] for(int i=1;i<=6;i++){ float3 q=w+N*.006f+L*len*(i-.5f+nz*.5f)/6; float4 c=mul(f.viewProj,float4(q,1)); float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(any(uv<0)||any(uv>=1)) break; float dz=c.w-.1f/max(Z.Load(int3(((uint2)(uv*f.inres.xy)),0)),1e-6f); if(dz>.006f+dist*.0008f+dist*.0045f*(1-nl)*(1-nl)&&dz<.10f+dist*.01f){ sh*=mix(trans>0?.55f:.12f,1.f,smoothstep(15.f,33.f,dist)); break; } } } }
    float3 F0=mix(sea?((float3)(.02)):((float3)(.04)),alb,metal), diff=alb*(1-metal), sun=f.sunCol.rgb*sh; float a=max(rough*rough,.0035f), Fc=coat>0?(.04f+.96f*pow(1-nv,5.f))*coat:0;
    float3 c=diff*Ed.SampleLevel(smpSky,dirUV(N,rot),0).rgb*ao*f.fill.x; { float l=lum(c); c=mix(((float3)(l)),c,f.fill.z); } if(nl>0&&sh>0) c+=litBy(L,sun,N,V,diff,F0,a,nv,coat);
    // the sunlit ground throws light back up: it brightens whatever looks down or sideways
    if(night<.5f&&!sea){ const float b=f.roadc.z; const float3 soil=b==DESERT?float3(.44,.25,.13):b==ALPINE?mix(float3(.09,.10,.05),float3(.62,.66,.74),smoothstep(118.f,150.f,w.y)):float3(.17,.14,.08); const float open=smoothstep(hill.SampleLevel(smpC,mapUV(w.xz),0).r-1,hill.SampleLevel(smpC,mapUV(w.xz),0).r+1,w.y+.35f); c+=diff*f.sunCol.rgb*soil*L.y*(.5f-.5f*N.y)*(.20f+.55f*open)*ao; }
    if(trans>0) c+=sun*alb*trans*(.10f+.9f*pow(saturate(dot(vd,L)),3.f))*.55f*ao;                     // light coming through leaves and grass
    // sky and, on wet or polished flat things, the scene itself
    float3 R=reflect(-V,N); if(sea||N.y>.8f) R.y=fabs(R.y); float so=saturate(pow(nv+ao,exp2(-16*rough-1))-1+ao)*mix(1.f,.55f,saturate(occ*2)); float3 spec=envSpec(E,R,rough,rot); if(!sea&&rough<.30f&&N.y>.8f) spec=mix(spec,skySeen(R,6,sky,E,Ed),smoothstep(.30f,.12f,rough)); else if(!sea&&sh<1) spec*=mix(1.f,.6f+.4f*sh,smoothstep(.5f,.1f,rough)*(1-night));
    if(rough<.55f&&(sea||N.y>.80f)&&(dist<340||(sea&&dist<3000))){ float3 Rm=R; if(!sea&&rough>.07f){ float x1=min(fract(nz*7.13f+.37f),.80f), an=nz*6.283f*5, tn=a*sqrt(x1/(1-x1)); float3 tx=normalize(cross(N,float3(1,0,0))), ty=cross(N,tx), Hh=normalize(N+(tx*cos(an)+ty*sin(an))*tn); Rm=reflect(-V,Hh); if(Rm.y<.02f) Rm=R; } float4 m=mirror(w+N*.012f,Rm,dist,nz,rough,Z,last,soft1,soft2); spec=mix(spec,m.rgb,m.a*smoothstep(.55f,.42f,rough)*(sea?1.f:smoothstep(340.f,250.f,dist))); }
    c+=spec*envBRDF(F0,rough,nv)*so; if(coat>0) c=c*(1-Fc)+envSpec(E,reflect(-V,N),.03f,rot)*Fc*so;
    // lamps that stand still (looked up in a grid) and lamps that move
    if(night>0||nMoving>0){
        if(night>0){ int2 cl=((int2)((w.xz-f.map.xy)/16)); if(all(cl>=0)&&all(cl<512)){ LampCell q=cells[cl.y*512+cl.x]; [loop] for(int i=0;i<12&&lampId(q,i)!=65535;i++){ float3 k=oneLamp(lamps[lampId(q,i)],w,N,V,diff,F0,alb,a,nv,coat,trans)*mix(.35f,1.f,ao); if(max(k.r,k.b)>1e-4f) for(int j=0;j<3;j++) if(f.lampSh[j]==float(lampId(q,i))&&dist<90){ float4 p=mul(f.shadow[j],float4(w+N*.025f,1)); float2 uv=p.xy/p.w*float2(.5,-.5)+.5; if(p.w>.3f&&all(uv>.01f)&&all(uv<.99f)){ float s=0; [loop] for(int t=0;t<6;t++){ float r=sqrt((t+nz)/6)*3.2f/1536, an=t*2.39996f+nz*6.283f; s+=S.SampleCmpLevelZero(smpSh,float3(uv+float2(cos(an),sin(an))*r,j),p.z/p.w*1.008f); } k*=s/6; } } c+=k; } } }
        [loop] for(int i=0;i<nMoving;i++) c+=oneLamp(moving[i],w,N,V,diff,F0,alb,a,nv,coat,trans); }
    if(lamp) c=alb*(.5f+m4.y*40); if(night>.5f) c+=Em.Load(int3(px,0)).rgb;
    if(dist>25) c=c*air.a+air.rgb+glow*(1-air.a); return float4(c,1);
}
#endif

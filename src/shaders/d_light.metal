// ================= lighting: one pass over the whole picture
static float shadowAt(float3 w,float3 N,constant Frame&f,depth2d_array<float> S,float ang) {
    float2 cs=float2(cos(ang),sin(ang));
    for(int i=0;i<3;i++){ float tex=(i==0?16.f:i==1?80.f:520.f)/2048; float4 p=f.shadow[i]*float4(w+N*tex*1.6f,1); float2 uv=p.xy*float2(.5,-.5)+.5; if(any(uv<.02f)||any(uv>.98f)||p.z<=0||p.z>=1) continue; float s=0, rad=(i==0?2.6f:i==1?1.5f:1.2f)/2048;
        for(int k=0;k<10;k++){ float r=sqrt((k+.5f)/10), a=k*2.39996f; float2 o=float2(cos(a),sin(a))*r; o=float2(o.x*cs.x-o.y*cs.y,o.x*cs.y+o.y*cs.x); s+=S.sample_compare(smpSh,uv+o*rad,i,p.z+(i==2?.0012f:.0006f)); } return s/10; }
    return 1;
}
static float D(float nh,float a){ float a2=a*a,d=nh*nh*(a2-1)+1; return a2/(PI*d*d); }
static float Vis(float nv,float nl,float a){ float k=a*.5f; return .25f/((nv*(1-k)+k)*(nl*(1-k)+k)); }
static float3 envBRDF(float3 F0,float r,float nv){ float4 c0=float4(-1,-.0275,-.572,.022),c1=float4(1,.0425,1.04,-.04),q=r*c0+c1; float a=min(q.x*q.x,exp2(-9.28f*nv))*q.x+q.y; float2 ab=float2(-1.04,1.04)*a+q.zw; return F0*ab.x+ab.y; }
static float3 envSpec(texture2d<float> E,float3 r,float rough,float rot){ return E.sample(smpSky,dirUV(r,rot),level(rough*5)).rgb; }
static float3 lit(float3 L,float3 col,float3 N,float3 V,float3 diff,float3 F0,float a,float nv,float coat){ float nl=saturate(dot(N,L)); if(nl<=0) return 0; float3 H=normalize(L+V); float nh=saturate(dot(N,H)), fr=pow(1-saturate(dot(V,H)),5.f); float3 F=F0+(1-F0)*fr, c=diff/PI*(1-F)+F*min(D(nh,a)*Vis(nv,max(nl,.02f),a),60.f); if(coat>0) c+=coat*(.04f+.96f*fr)*min(D(nh,.0035f)*Vis(nv,max(nl,.02f),.0035f),900.f); return c*col*nl; }
// reflections of what is already on the screen: walk along the mirror ray until it goes behind something
static float4 mirror(float3 w,float3 R,float dist,float nz,constant Frame&f,depth2d<float> Z,texture2d<float> last) {
    float st=.18f+dist*.022f, t=0; for(int i=0;i<26;i++){
        t+=st; float3 q=w+R*(t-st*.55f*nz); float4 c=f.viewProj*float4(q,1); if(c.w<.12f) break; float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(any(uv<0)||any(uv>1)) break; float z=Z.read(uint2(uv*f.inres.xy)), dz=c.w-(z>0?.1f/z:1e6f);
        if(dz>0){ if(dz>st*1.6f+.5f){ st*=1.20f; continue; } float lo=t-st,hi=t; for(int k=0;k<4;k++){ float m=(lo+hi)/2; float4 e=f.viewProj*float4(w+R*m,1); float2 u=e.xy/e.w*float2(.5,-.5)+.5; float zz=Z.read(uint2(saturate(u)*(f.inres.xy-1))); if(e.w>(zz>0?.1f/zz:1e6f)) hi=m; else lo=m; }
            float4 p=f.prevViewProjNJ*float4(w+R*hi,1); float2 h=p.xy/p.w*float2(.5,-.5)+.5, e=smoothstep(0.f,.08f,h)*smoothstep(1.f,.92f,h); return float4(last.sample(smpC,h).rgb,e.x*e.y*saturate(1.6f-i/18.f)); }
        st*=1.20f; }
    return 0;
}
struct LampCell { ushort id[8]; };
fragment float4 light_fs(FS v [[stage_in]], constant Frame&f [[buffer(0)]], const device Light*lamps [[buffer(1)]], const device LampCell*cells [[buffer(2)]], constant Light*moving [[buffer(3)]], constant int&nMoving [[buffer(4)]],
    texture2d<float> G0 [[texture(0)]], texture2d<float> G1 [[texture(1)]], texture2d<float> G2 [[texture(2)]], depth2d<float> Z [[texture(3)]], depth2d_array<float> S [[texture(4)]], texture2d<float> sky [[texture(5)]], texture2d<float> E [[texture(6)]], texture2d<float> Ed [[texture(7)]], texture2d<float> hill [[texture(8)]], texture2d<float> last [[texture(9)]]) {
    uint2 px=uint2(v.pos.xy); float z=Z.read(px); float2 nd=float2(v.uv.x*2-1,1-v.uv.y*2); float rot=f.sun.w, night=f.sunCol.w; float3 L=f.sun.xyz; float4 h=f.invViewProj*float4(nd,max(z,1e-6f),1); float3 w=h.xyz/h.w, V=normalize(f.eye.xyz-w), vd=-V; float sd=saturate(dot(vd,L));
    float3 glow=f.sunCol.rgb*(.012f*pow(sd,24.f)+.05f*pow(sd,350.f)), fogc=mix(Ed.sample(smpSky,dirUV(normalize(float3(vd.x,.22,vd.z)),rot)).rgb,E.sample(smpSky,dirUV(normalize(float3(vd.x,max(vd.y,.05f),vd.z)),rot),level(4)).rgb,.65f);
    if(z==0){ float3 s=min(sky.sample(smpSky,dirUV(vd,rot),level(0)).rgb,40.f); s=mix(s,fogc,smoothstep(.09f,-.01f,vd.y)*.75f); return float4(s+glow,1); }
    float4 a4=G0.read(px),n4=G1.read(px),m4=G2.read(px); float3 alb=a4.rgb*a4.rgb, N=normalize(n4.xyz); float rough=n4.w, metal=m4.x, coat=m4.y, trans=m4.z; bool lamp=m4.w>.9f, sea=m4.w>.4f&&!lamp; if(lamp) coat=0; float dist=distance(w,f.eye.xyz), nv=max(dot(N,V),.04f), nl=saturate(dot(N,L)), nz=ign(v.pos.xy,f.jitter.z);
    // corners and creases get less sky: look around in the depth picture
    float occ=0, eyeZ=dot(w-f.eye.xyz,f.fwd.xyz); if(dist<160&&!sea){ const int K=10; float3 t=normalize(cross(N,fabs(N.y)<.9f?float3(0,1,0):float3(1,0,0))),b=cross(N,t); for(int i=0;i<K;i++){ float u=(i+nz)/K, an=i*2.39996f+nz*6.283f, y=1-u*.92f, s=sqrt(1-y*y), R=(i&1)?.28f:1.15f; float3 q=w+N*.012f+(t*cos(an)*s+b*sin(an)*s+N*y)*R*(.25f+.75f*fract(u*7.3f+nz)); float4 c=f.viewProj*float4(q,1); float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(any(uv<0)||any(uv>=1)) continue; float zz=Z.read(uint2(uv*f.inres.xy)), dz=c.w-.1f/max(zz,1e-6f); occ+=step(.012f+eyeZ*.0012f,dz)*smoothstep(R*2.2f,R*.6f,dz); } occ/=K; }
    float ao=a4.a*saturate(1-1.15f*occ), sh=0;
    if(night<.99f){ float top=hill.sample(smpC,mapUV(w.xz,f)).r; sh=smoothstep(top-.9f,top+.9f,w.y+.35f); if(sh>0) sh*=shadowAt(w,N,f,S,nz*6.283f);
        if(sh>0&&dist<60&&(nl>0||trans>0)&&!sea){ float len=.10f+dist*.012f; for(int i=1;i<=8;i++){ float3 q=w+N*.006f+L*len*(i-.5f+nz*.5f)/8; float4 c=f.viewProj*float4(q,1); float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(any(uv<0)||any(uv>=1)) break; float dz=c.w-.1f/max(Z.read(uint2(uv*f.inres.xy)),1e-6f); if(dz>.006f+dist*.0008f&&dz<.10f+dist*.01f){ sh*=trans>0?.55f:.12f; break; } } } }
    float3 F0=mix(sea?float3(.02):float3(.04),alb,metal), diff=alb*(1-metal), sun=f.sunCol.rgb*sh; float a=max(rough*rough,.0035f), Fc=coat>0?(.04f+.96f*pow(1-nv,5.f))*coat:0;
    float3 c=diff*Ed.sample(smpSky,dirUV(N,rot)).rgb*ao; if(nl>0&&sh>0) c+=lit(L,sun,N,V,diff,F0,a,nv,coat);
    if(trans>0) c+=sun*alb*trans*(.10f+.9f*pow(saturate(dot(vd,L)),3.f))*.55f*ao;                     // light coming through leaves and grass
    // sky and, on wet or polished flat things, the scene itself
    float3 R=reflect(-V,N); if(sea||N.y>.8f) R.y=fabs(R.y); float so=saturate(pow(nv+ao,exp2(-16*rough-1))-1+ao)*mix(1.f,.55f,saturate(occ*2)); float3 spec=envSpec(E,R,rough,rot); if(!sea&&sh<1) spec*=mix(1.f,.6f+.4f*sh,smoothstep(.5f,.1f,rough)*(1-night));
    if(rough<.33f&&(sea||N.y>.75f)){ float4 m=mirror(w+N*.01f,normalize(R+(sea?float3(0):(float3(fract(nz*7.1f),fract(nz*13.7f),fract(nz*29.3f))-.5f)*rough*.5f)),dist,nz,f,Z,last); spec=mix(spec,m.rgb,m.a*smoothstep(.33f,.2f,rough)); }
    c+=spec*envBRDF(F0,rough,nv)*so; if(coat>0) c=c*(1-Fc)+envSpec(E,reflect(-V,N),.03f,rot)*Fc*so;
    // lamps that stand still (looked up in a grid) and lamps that move
    if(night>0||nMoving>0){
        auto one=[&](Light l){ float3 d=l.posR.xyz-w; float r2=dot(d,d), R2=l.posR.w*l.posR.w; if(r2>=R2) return float3(0); float3 e=d*rsqrt(r2); float at=1-r2/R2; at=at*at/(r2+.6f); if(l.dir.w>-1) at*=smoothstep(l.dir.w,mix(l.dir.w,1.f,.45f),dot(-e,l.dir.xyz)); if(at<=0) return float3(0); return lit(e,l.col.rgb*at,N,V,diff,F0,max(a,.006f),nv,coat*.5f)+(trans>0?l.col.rgb*at*alb*.08f:float3(0)); };
        if(night>0){ int2 cl=int2((w.xz-f.map.xy)/16); if(all(cl>=0)&&all(cl<512)){ LampCell q=cells[cl.y*512+cl.x]; for(int i=0;i<8&&q.id[i]!=65535;i++) c+=one(lamps[q.id[i]])*mix(.35f,1.f,ao); } }
        for(int i=0;i<nMoving;i++) c+=one(moving[i]); }
    if(lamp) c=alb*(.5f+m4.y*40);
    float hd=dist*exp(-max(0.f,(w.y+f.eye.y)*.5f-5)*.012f), fog=1-exp(-pow(hd*.00042f*f.look.y,1.15f)); c=mix(c,fogc*(1+.5f*pow(sd,6.f))+f.sunCol.rgb*.05f*pow(sd,10.f),fog);
    return float4(c+glow*fog,1);
}

// ================= ground materials, shared by the hills and the roadside
struct Mat { float3 a, dn; float ao, r; };                   // colour, how far to tip the normal, occlusion, roughness
static Mat mixm(Mat a,Mat b,float t){ return {mix(a.a,b.a,t),mix(a.dn,b.dn,t),mix(a.ao,b.ao,t),mix(a.r,b.r,t)}; }
// a photo texture that stays sharp: its size on the ground grows with distance, in steps that melt into each other
static Mat photo(array<texture2d<float>,8> T,int k,float2 p,float2 dx,float2 dy,float base,float dist,float lb,int side) {
    float l=clamp(log2(max(dist,1.f)/26.f),0.f,6.f), fl=floor(l), fr=smoothstep(.34f,.66f,l-fl), s0=base*exp2(-fl), s1=s0*.5f, g=exp2(lb); float2 u0=p*s0+fl*.37f, u1=p*s1+(fl+1)*.37f;
    float3 a; float4 q; if(fr<.99f){ gradient2d G(dx*s0*g,dy*s0*g); a=T[k*2].sample(smpG,u0,G).rgb; q=T[k*2+1].sample(smpG,u0,G); if(fr>.01f){ gradient2d G1(dx*s1*g,dy*s1*g); a=mix(a,T[k*2].sample(smpG,u1,G1).rgb,fr); q=mix(q,T[k*2+1].sample(smpG,u1,G1),fr); } } else { gradient2d G1(dx*s1*g,dy*s1*g); a=T[k*2].sample(smpG,u1,G1).rgb; q=T[k*2+1].sample(smpG,u1,G1); }
    float2 n=q.xy*2-1; float3 dn=side==0?float3(n.x,0,-n.y):side==1?float3(0,n.y,n.x):float3(n.x,n.y,0); return {a,dn,q.w,q.z};
}
static Mat cliff(array<texture2d<float>,8> T,float3 w,float3 N,float base,float dist,float lb) {        // rock faces need the photo from the side
    float3 k=pow(fabs(N),6.f); k/=k.x+k.y+k.z; float3 dx=dfdx(w),dy=dfdy(w); Mat m={0,0,0,0}; auto add=[&](Mat q,float t){ m.a+=q.a*t; m.dn+=q.dn*t; m.ao+=q.ao*t; m.r+=q.r*t; };
    if(k.y>.04f) add(photo(T,3,w.xz,dx.xz,dy.xz,base,dist,lb,0),k.y);
    if(k.x>.04f) add(photo(T,3,float2(w.z,-w.y),float2(dx.z,-dx.y),float2(dy.z,-dy.y),base,dist,lb,1),k.x);
    if(k.z>.04f) add(photo(T,3,float2(w.x,-w.y),float2(dx.x,-dx.y),float2(dy.x,-dy.y),base,dist,lb,2),k.z);
    float s=(k.y>.04f?k.y:0)+(k.x>.04f?k.x:0)+(k.z>.04f?k.z:0); m.a/=s; m.dn/=s; m.ao/=s; m.r/=s; return m;
}
static Mat grey(Mat m,float t,float3 tint){ m.a=mix(m.a,float3(lum(m.a)),t)*tint; return m; }
static Mat groundMat(float3 w,float3 N,float4 inf,float dist,constant Frame&f,array<texture2d<float>,8> T,texture2d<float> Nz) {
    float rd=inf.r*RD_MAX, hollow=inf.g*2-1, soil=inf.b*2-1, lb=f.roadc.w, edge=f.roadc.x; int biome=int(f.roadc.z);
    float3 n1=Nz.sample(smpR,w.xz/53).rgb*2-1, n2=Nz.sample(smpR,w.zx/411).rgb*2-1, n3=Nz.sample(smpR,w.xz/6.1f).rgb*2-1; float macro=n2.r, med=n1.g, fine=n3.b, slope=1-N.y;
    float2 dx=dfdx(w.xz),dy=dfdy(w.xz); Mat m;
    float bare=saturate(smoothstep(.17f,.36f,slope+med*.10f+macro*.05f-soil*.10f)*.85f+smoothstep(edge+3.0f,edge+.5f,rd+med*1.5f+fine*.8f));
    float rock=smoothstep(.27f,.40f,slope+med*.09f-soil*.12f+fine*.03f);
    if(biome==COAST){
        Mat gr=photo(T,1,w.xz,dx,dy,.36f,dist,lb,0); float green=saturate(.24f-hollow*.55f+soil*.7f+macro*.9f+med*.35f), l=lum(gr.a)/.19f;      // the photo gives the grain, we give the colour
        gr.a=mix(float3(.43,.305,.125),float3(.185,.200,.066),green*.80f)*mix(1.f,l,.80f)*(.92f+.25f*med+.10f*fine);
        float scrub=smoothstep(.10f,.42f,n1.r*.6f+n3.g*.55f+macro*.35f-hollow*.25f)*smoothstep(edge+7,edge+26,rd)*smoothstep(90.f,280.f,dist)*(1-bare); gr.a=mix(gr.a,float3(.070,.076,.030)*(1+.5f*fine),scrub*.75f);   // bushes seen from far away
        m=gr; if(bare>.01f){ Mat ea=grey(photo(T,2,w.xz,dx,dy,.30f,dist,lb,0),.35f,float3(1.18,1.06,.90)); m=mixm(m,ea,bare); }
        if(rock>.01f){ Mat ro=grey(cliff(T,w,N,.11f,dist,lb),.45f,float3(1.18,1.10,1.0)); ro.a*=.84f+.34f*macro+.20f*hollow; ro.dn*=1.35f; m=mixm(m,ro,rock); }
        float shore=smoothstep(4.2f,1.4f,w.y+med*1.1f)*smoothstep(.40f,.2f,slope), wetS=smoothstep(1.0f,.25f,w.y); m.a=mix(m.a,mix(float3(.52,.42,.29),float3(.20,.155,.105),wetS)*(.9f+.2f*fine),shore); m.r=mix(m.r,mix(.95f,.28f,wetS),shore); m.dn*=1-.7f*shore;
        if(rock>.2f&&w.y<3.5f) { float k=smoothstep(3.2f,.8f,w.y+fine*.6f)*rock; m.a*=1-.55f*k; m.r=mix(m.r,.3f,k); }                       // rocks wet from the sea
    }
    m.dn*=1.15f; m.ao*=saturate(.72f+.36f*inf.a); return m;
}

// ================= the land: rings of grid around the camera, finer near, coarser far
struct GridU { float2 centre; float step; float lod; };
vertex TO terrain_vs(uint id [[vertex_id]], constant Frame&f [[buffer(0)]], constant GridU&u [[buffer(1)]], constant int&N [[buffer(2)]], texture2d<float> H [[texture(0)]], texture2d<float> I [[texture(1)]]) {
    float s=u.step, edge=f.roadc.x+VERGE; float2 q=u.centre+(float2(id%(N+1),id/(N+1))-N/2)*s; float rd=I.sample(smpC,mapUV(q,f),level(u.lod)).r*RD_MAX, y=landH(H,q,f,u.lod);
    if(s<1.5f) y+=detail(q.x,q.y,rd,edge); else y-=(1-smoothstep(edge+1+s,edge+4+s*3,rd))*s*.16f; y-=.03f*(s-.5f); float3 w=float3(q.x,y,q.y); return {f.viewProj*float4(w,1),w};
}
static GB groundOut(float3 w,float3 N,Mat m,float2 vel){ N=normalize(N+m.dn); return {float4(sqrt(saturate(m.a)),saturate(m.ao)),float4(N,clamp(m.r,.06f,1.f)),float4(0),vel}; }
fragment GB terrain_fs(TO v [[stage_in]], constant Frame&f [[buffer(0)]], array<texture2d<float>,8> T [[texture(0)]], texture2d<float> Nm [[texture(8)]], texture2d<float> I [[texture(9)]], texture2d<float> Nz [[texture(10)]]) {
    float2 uv=mapUV(v.w.xz,f); float3 N=landN(Nm,uv); return groundOut(v.w,N,groundMat(v.w,N,I.sample(smpT,uv),distance(v.w,f.eye.xyz),f,T,Nz),motion(v.w,v.w,f));
}

// ================= the road: its own strip of mesh; uv = metres round the lap, metres right of the centre
struct RO { float4 pos [[position]]; float3 w, n, t; float2 uv; float4 col; };
vertex RO road_vs(uint id [[vertex_id]], constant Frame&f [[buffer(0)]], const device Vtx*V [[buffer(2)]]) { Vtx v=V[id]; float3 w=v.p; return {f.viewProj*float4(w,1),w,float3(v.n),float3(float(v.jn.x)/127.5f-1,0,float(v.jn.y)/127.5f-1),v.uv,float4(v.col)/255}; }
fragment GB road_fs(RO v [[stage_in]], constant Frame&f [[buffer(0)]], array<texture2d<float>,8> T [[texture(0)]], texture2d<float> Nm [[texture(8)]], texture2d<float> I [[texture(9)]], texture2d<float> Nz [[texture(10)]]) {
    float3 w=v.w, N=normalize(v.n), tn=normalize(v.t), rt=normalize(cross(N,tn)); float s=v.uv.x, d=v.uv.y, a=fabs(d), H=f.roadc.x, dist=distance(w,f.eye.xyz), lb=f.roadc.w; int biome=int(f.roadc.z); float2 dx=dfdx(w.xz),dy=dfdy(w.xz); float coat=0;
    float3 e1=Nz.sample(smpR,w.xz/2.3f).rgb*2-1, e2=Nz.sample(smpR,w.xz/23).rgb*2-1, e3=Nz.sample(smpR,float2(s/31,d/19)).rgb*2-1;
    float edge=H+e2.g*.30f+e1.r*.20f-.12f, tar=smoothstep(edge+.05f+dist*.0006f,edge-.05f-dist*.0006f,a); Mat m;
    if(tar<.999f){ float2 uv=mapUV(w.xz,f); float4 inf=I.sample(smpT,uv); inf.r=min(inf.r,a/RD_MAX); inf.g=.5f; inf.b=.5f; m=groundMat(w,N,inf,dist,f,T,Nz); }
    if(tar>.001f){
        Mat r=photo(T,0,w.xz,dx,dy,.46f,dist*.40f,lb,0); float grain=lum(r.a)/max(lum(T[0].sample(smpR,w.xz*.46f,level(6)).rgb),.01f); grain=mix(grain,1.f,smoothstep(26.f,70.f,dist));
        float run=Nz.sample(smpR,float2(s/97,d/2.1f)).g*2-1, run2=Nz.sample(smpR,float2(s/37,d/.62f)).b*2-1; r.a=float3(.120,.115,.108)*mix(1.f,grain,.85f)*(1+.30f*run+.17f*run2+.12f*e2.r); r.r=.86f-.10f*run2; r.ao*=.85f;
        float lane=fabs(a-H*.34f), worn=smoothstep(.36f,.0f,fabs(lane-.72f)); r.a*=1-.20f*worn; r.r-=.12f*worn;                                        // wheel tracks polished by traffic
        r.a*=1-.26f*smoothstep(.45f,.0f,lane)*saturate(.55f+e3.b);                                                                                  // oil down the middle of each lane
        float patch=smoothstep(.30f,.33f,Nz.sample(smpR,float2(s/190,floor(d/(H*.67f)+.5f)*.37f+.2f)).r*2-1); r.a*=1-.30f*patch; r.r-=.05f*patch;     // repairs
        float sn=d+(Nz.sample(smpR,float2(s/23,.31f+floor(s/171)*.17f)).g-.5f)*3.4f-(h01(int(floor(s/171)),7)-.5f)*H*1.5f, seal=smoothstep(.040f+dist*.0009f,.022f,fabs(sn))*step(.42f,h01(int(floor(s/171)),3))*smoothstep(0.f,6.f,fmod(s,171.f))*smoothstep(171.f,165.f,fmod(s,171.f)); r.a=mix(r.a,float3(.017),seal*.9f); r.r=mix(r.r,.38f,seal); r.dn*=1-.7f*seal;   // cracks somebody sealed with tar
        float2 cp=w.xz/9.7f+e1.rg*.035f; float cr=fabs(Nz.sample(smpR,cp*float2(1,.6f)).g-.5f), crack=smoothstep(.012f,.003f,cr)*smoothstep(.05f,.45f,e2.b)*(1-patch)*smoothstep(55.f,18.f,dist); r.a*=1-.75f*crack; r.r=mix(r.r,.45f,crack*.6f);
        float rub=v.col.r*smoothstep(1.5f,.2f,fabs(d-(v.col.g*2-1)*H))*saturate(.65f+.7f*Nz.sample(smpR,float2(s/140,d/1.3f)).b); r.a*=1-.45f*rub; r.r-=.12f*rub;   // rubber laid down where everybody brakes
        float aa=max(fwidth(d),.004f), wear=saturate(.86f+.55f*e1.b+.30f*e2.r), yel=0, whi=smoothstep(.065f+aa,.065f-aa,fabs(a-(H-.38f)));
        float dash=smoothstep(.0f,.12f,fract(s/12))*smoothstep(.37f,.25f,fract(s/12)); bool twin=v.col.b>.5f;                                            // solid double line in bends, broken line on straights
        if(biome==ALPINE) whi=max(whi,smoothstep(.06f+aa,.06f-aa,a)*(twin?1.f:dash)); else yel=twin?smoothstep(.055f+aa,.055f-aa,fabs(a-.13f)):smoothstep(.065f+aa,.065f-aa,a)*dash;
        float paint=max(yel,whi)*wear; r.a=mix(r.a,yel>whi?float3(.66,.36,.035):float3(.66,.645,.60),paint*.93f); r.r=mix(r.r,.50f,paint); r.dn*=1-.4f*paint;
        float sl=s<f.roadc.y*.5f?s:s-f.roadc.y; if(fabs(sl)<1.6f&&a<H-.4f){ float2 q=floor(float2(sl+1.6f,d+H)/.4f); float ck=fmod(q.x+q.y,2.f); r.a=mix(r.a,ck>.5f?float3(.70):float3(.018),smoothstep(1.6f,1.57f,fabs(sl))*saturate(wear+.2f)); r.r=.5f; }
        float dirt=smoothstep(H-1.1f,H+.1f,a+e2.r*.8f+e1.g*.25f); r.a=mix(r.a,r.a*.5f+float3(.105,.078,.050),dirt*.7f); r.r=mix(r.r,.95f,dirt);
        float wet=f.look.x*saturate(.55f+e3.r*.9f+e2.g*.5f)*(1-dirt*.5f); if(wet>0){ float pud=smoothstep(.45f,.8f,wet+.25f*e2.r); r.a*=1-.45f*wet; r.r=mix(r.r,mix(.32f,.045f,pud),wet); r.dn*=1-.9f*pud-.4f*wet*(1-pud); }
        r.r=clamp(r.r,.05f,1.f); m=tar>.999f?r:mixm(m,r,tar); }
    N=normalize(N+(tar>.5f?.8f:1.f)*m.dn*smoothstep(420.f,60.f,dist)); return {float4(sqrt(saturate(m.a)),m.ao),float4(N,clamp(m.r,.05f,1.f)),float4(0,coat,0,0),motion(w,w,f)};
}

// ================= sea
vertex TO water_vs(uint id [[vertex_id]], constant Frame&f [[buffer(0)]]) { float2 q=float2((0x32>>id)&1,(0x2C>>id)&1)*2-1; float3 w=float3(f.eye.x+q.x*14000,0,f.eye.z+q.y*14000); return {f.viewProj*float4(w,1),w}; }
fragment GB water_fs(TO v [[stage_in]], constant Frame&f [[buffer(0)]], texture2d<float> H [[texture(0)]], texture2d<float> Wv [[texture(1)]], texture2d<float> Nz [[texture(2)]]) {
    float3 w=v.w; float dist=distance(w,f.eye.xyz), t=f.eye.w, calm=f.roadc.z==COAST?1.f:.45f; float2 p=w.xz;
    float2 g=Wv.sample(smpR,p/83+float2(.010f,.006f)*t).xy*.9f+Wv.sample(smpR,float2(p.y,-p.x)/29+float2(-.017f,.021f)*t).xy*.75f+Wv.sample(smpR,p/7.1f+float2(.05f,-.043f)*t).xy*.55f; g*=calm*mix(1.f,.55f,smoothstep(200.f,2500.f,dist)); float3 N=normalize(float3(-g.x,1,-g.y));
    float deep=max(0.f,-landH(H,p,f,0)), n=Nz.sample(smpR,p/5.3f+t*.011f).r, n2=Nz.sample(smpR,p/1.7f-t*.02f).g, sw=.5f+.5f*sin(t*.7f+p.y*.03f+Nz.sample(smpR,p/90).r*14);
    float foam=smoothstep(1.7f+sw*1.3f,.15f,deep+(n-.5f)*2.2f)*smoothstep(.36f,.62f,n2*.6f+n*.45f)*smoothstep(9.f,2.f,deep)*calm; foam=max(foam,smoothstep(.40f,.62f,length(g)*.9f+n*.35f-.18f)*.35f*(calm>.9f));
    float3 c=mix(float3(.024,.085,.090),float3(.0045,.020,.032),saturate(deep/7)); c=mix(c,float3(.72,.74,.74),foam*.8f);
    return {float4(sqrt(c),1),float4(N,mix(clamp(.055f+dist*.00006f,.055f,.20f),.8f,foam)),float4(0,0,0,.5f),motion(w,w,f)};
}

// ================= grass, planted by the GPU every frame, only where the camera looks
struct GrassU { float2 centre; float cell; int side; float hgt, wid; float inner, outer; };
struct Blade { packed_float3 p; float H; float wid, r0, r1, tone; };
kernel void grass_place(uint2 g [[thread_position_in_grid]], constant Frame&f [[buffer(0)]], constant GrassU&u [[buffer(1)]], device Blade*B [[buffer(2)]], device atomic_uint*args [[buffer(3)]], constant uint&cap [[buffer(4)]], texture2d<float> H [[texture(0)]], texture2d<float> Nm [[texture(1)]], texture2d<float> I [[texture(2)]], texture2d<float> Nz [[texture(3)]]) {
    int2 c=int2(floor(u.centre/u.cell))+int2(g)-u.side/2; float r0=h01(c.x,c.y), r1=h01(c.x+7919,c.y); float2 p=(float2(c)+float2(r0,r1))*u.cell; float dc=distance(p,f.eye.xz); if(dc<u.inner||dc>u.outer) return;
    float2 uv=mapUV(p,f); float y=landH(H,p,f,0); if(y<2.8f) return; float4 q=f.viewProjNJ*float4(p.x,y+.2f,p.y,1); if(dc>3&&(q.w<.2f||fabs(q.x)>q.w*1.06f+1||fabs(q.y)>q.w*1.06f+2)) return;
    float edge=f.roadc.x+VERGE; float4 inf=I.sample(smpC,uv,level(0)); float d=inf.r*RD_MAX, r2=h01(c.x,c.y+104729), r3=h01(c.x+31,c.y+977); float3 n1=Nz.sample(smpR,p/53,level(0)).rgb, n3=Nz.sample(smpR,p/6.1f,level(0)).rgb; if(d<edge-.35f+r2*.9f+n3.g*1.1f) return;
    float ny=landN(Nm,uv).y, sl=1-ny; if(sl>.33f) return; float tuft=smoothstep(.36f,.62f,n3.r*.62f+n1.r*.42f), dens=(tuft*.92f+.08f)*smoothstep(edge-.4f,edge+2.4f,d)*smoothstep(.33f,.16f,sl); if(r3>dens) return;
    float macro=Nz.sample(smpR,p.yx/411,level(0)).r*2-1, green=saturate(.30f-(inf.g*2-1)*.55f+(inf.b*2-1)*.7f+macro*.9f+(n1.g*2-1)*.35f);
    float ht=u.hgt*(.45f+.65f*r2)*(.45f+.95f*n1.r)*(.6f+.5f*tuft)*smoothstep(u.outer,u.outer*.72f,dc)*smoothstep(edge-.6f,edge+1.8f,d); y+=detail(p.x,p.y,d,edge); uint k=atomic_fetch_add_explicit(&args[1],1,memory_order_relaxed);
    if(k<cap){ B[k].p=float3(p.x,y,p.y); B[k].H=ht; B[k].wid=max(u.wid,dc*.00105f*(1.35f-.5f*r2)); B[k].r0=r0; B[k].r1=r1; B[k].tone=green; }
}
kernel void grass_args(device uint*a [[buffer(0)]], constant uint&cap [[buffer(1)]], uint i [[thread_position_in_grid]]) { a+=i*4; a[0]=i==0?7:i==1?5:3; a[1]=min(a[1],cap); a[2]=0; a[3]=0; }
struct GO { float4 pos [[position]]; float3 w, n, c; float k; };
vertex GO grass_vs(uint id [[vertex_id]], uint in [[instance_id]], constant Frame&f [[buffer(0)]], const device Blade*B [[buffer(1)]], constant uint&corners [[buffer(2)]], texture2d<float> Nz [[texture(0)]]) {
    Blade b=B[in]; float3 g=b.p; float r2=fract(b.r0*17.3f+b.r1*5.1f), r3=fract(b.r0*9.7f+b.r1*31.7f), k=float(id/2)/float(corners/2), side=(id&1)?1:-1; if(id==corners-1){ k=1; side=0; }
    float an=b.r1*6.283f; float3 rt=float3(cos(an),0,sin(an)), fw=float3(-rt.z,0,rt.x); float t=f.eye.w, gust=Nz.sample(smpR,g.xz/64+float2(.021f,.012f)*t,level(1)).r, sway=(gust-.40f)*.75f+sin(t*4.6f+b.r0*30)*.045f, bend=.15f+.55f*r3;
    float3 P=g+rt*side*b.wid*(1-k*.80f)+fw*bend*b.H*k*k+float3(.8,0,.35)*sway*b.H*k*k; P.y+=b.H*k*(1-.25f*bend*k);
    float3 dry=mix(float3(.52,.375,.155),float3(.43,.325,.125),r2), grn=mix(float3(.215,.245,.070),float3(.29,.285,.085),r2), c=mix(dry,grn,b.tone*.8f); float far=smoothstep(25.f,120.f,distance(b.p,packed_float3(f.eye.xyz)));
    return {f.viewProj*float4(P,1),P,normalize(float3(0,1,0)*.85f+fw*-.32f+rt*side*.42f),c*mix(.46f+.66f*k,.92f,far)*(1+.30f*(r3-.5f)*(1-.6f*far)),max(k,far)};
}
fragment GB grass_fs(GO v [[stage_in]], constant Frame&f [[buffer(0)]]) { return {float4(sqrt(v.c),mix(.42f,1.f,v.k)),float4(normalize(v.n),.60f),float4(0,0,.75f,0),motion(v.w,v.w,f)}; }

// ================= sky
fragment GB sky_fs(FS v [[stage_in]], constant Frame&f [[buffer(0)]]) { float2 nd=float2(v.uv.x*2-1,1-v.uv.y*2); float4 h=f.invViewProj*float4(nd,1e-5,1); float3 d=normalize(h.xyz/h.w-f.eye.xyz); float3 a=f.eye.xyz+d*1e5, b=f.prevEye.xyz+d*1e5; return {float4(0),float4(0,1,0,1),float4(0,0,0,1),motion(a,b,f)}; }

constexpr sampler smpR(filter::linear,mip_filter::linear,address::repeat,max_anisotropy(12));
constexpr sampler smpC(filter::linear,mip_filter::linear,address::clamp_to_edge);
constexpr sampler smpSky(filter::linear,mip_filter::linear,s_address::repeat,t_address::clamp_to_edge);
constexpr sampler smpSh(filter::linear,address::clamp_to_edge,compare_func::greater_equal);
#define PI 3.14159265f

struct GB { float4 albedo [[color(0)]]; float4 normal [[color(1)]]; float4 mat [[color(2)]]; float2 vel [[color(3)]]; };
struct VO { float4 pos [[position]]; float3 w, n, b; float4 cur, prv; float2 uv; float4 col, mr; float fade; };

static float2 velocity(float4 c,float4 p){ float2 a=c.xy/c.w, b=p.xy/p.w; return (a-b)*float2(.5,-.5); }   // uv moved since last frame
static float ign(float2 p,float n){ return fract(52.9829189f*fract(dot(p+5.588238f*fmod(n,64.f),float2(.06711056f,.00583715f)))); }
static float2 dirUV(float3 d,float rot){ return float2(fract((atan2(d.x,d.z)+rot)/(2*PI)+.5f),acos(clamp(d.y,-1.f,1.f))/PI); }
static float3 uvDir(float2 uv){ float p=(uv.x-.5f)*2*PI,t=uv.y*PI; return float3(sin(p)*sin(t),cos(t),cos(p)*sin(t)); }

// ================= environment light, made once from the sky photo
kernel void env_base(texture2d<float> sky [[texture(0)]], texture2d<float,access::write> o [[texture(1)]], uint2 g [[thread_position_in_grid]]) {
    float2 uv=(float2(g)+.5)/float2(o.get_width(),o.get_height()); float3 d=uvDir(uv);
    float3 c=min(sky.sample(smpSky,uv,level(2)).rgb,9.f), gr=float3(.055,.043,.030);
    o.write(float4(mix(gr,c,smoothstep(-.03f,.03f,d.y)),1),g);
}
static float2 hammersley(uint i,uint n){ return float2(float(i)/n,reverse_bits(i)*2.3283064365386963e-10f); }
kernel void env_filter(texture2d<float> src [[texture(0)]], texture2d<float,access::write> o [[texture(1)]], constant float&rough [[buffer(0)]], uint2 g [[thread_position_in_grid]]) {
    float3 n=uvDir((float2(g)+.5)/float2(o.get_width(),o.get_height())), t=normalize(cross(fabs(n.y)<.99?float3(0,1,0):float3(1,0,0),n)), b=cross(n,t); float3 s=0; float w=0; bool diff=rough<0; uint N=diff?1024:256; float a=rough*rough;
    for(uint i=0;i<N;i++){ float2 x=hammersley(i,N); float ph=2*PI*x.x; float3 l; float k;
        if(diff){ float r=sqrt(x.y); l=t*r*cos(ph)+b*r*sin(ph)+n*sqrt(1-x.y); k=1; }
        else { float ct=sqrt((1-x.y)/(1+(a*a-1)*x.y)), st=sqrt(1-ct*ct); float3 h=t*st*cos(ph)+b*st*sin(ph)+n*ct; l=reflect(-n,h); k=dot(n,l); }
        if(k>0){ s+=src.sample(smpSky,dirUV(l,0),level(diff?4:rough*4)).rgb*k; w+=k; } }
    o.write(float4(s/w,1),g);
}

// ================= ground, drawn as rings of grid around the camera
struct GridU { float2 centre; float step; int oct; };
vertex VO terrain_vs(uint id [[vertex_id]], constant Frame&f [[buffer(0)]], constant GridU&u [[buffer(1)]], constant int&N [[buffer(2)]]) {
    float2 q=u.centre+(float2(id%(N+1),id/(N+1))-N/2)*u.step; float3 w=float3(q.x,terrain(q.x,q.y,u.oct)-.035f*(u.step-.5f),q.y);
    VO o; o.pos=f.viewProj*float4(w,1); o.w=w; o.n=float3(0,1,0); o.b=w; o.cur=f.viewProjNJ*float4(w,1); o.prv=f.prevViewProjNJ*float4(w,1); o.uv=0; o.col=1; o.mr=0; o.fade=1; return o;
}
struct ShO { float4 pos [[position]]; float2 uv; float a; };
vertex ShO terrain_sh(uint id [[vertex_id]], constant float4x4&m [[buffer(0)]], constant GridU&u [[buffer(1)]], constant int&N [[buffer(2)]]) {
    float2 q=u.centre+(float2(id%(N+1),id/(N+1))-N/2)*u.step; return {m*float4(q.x,terrain(q.x,q.y,u.oct)-.05f*u.step,q.y,1),0,1};
}
static float3 nmap(float3 t){ return t*2-1; }
struct Mat { float3 a; float3 n; float ao, r; };
static Mat layer(texture2d<float> d,texture2d<float> n,texture2d<float> m,float2 uv){ float3 x=m.sample(smpR,uv).rgb; return {d.sample(smpR,uv).rgb,nmap(n.sample(smpR,uv).rgb),x.r,x.g}; }
static Mat mixm(Mat a,Mat b,float t){ return {mix(a.a,b.a,t),mix(a.n,b.n,t),mix(a.ao,b.ao,t),mix(a.r,b.r,t)}; }
fragment GB terrain_fs(VO v [[stage_in]], constant Frame&f [[buffer(0)]], array<texture2d<float>,12> T [[texture(0)]]) {
    float3 w=v.w; float dist=distance(w,f.eye.xyz), d=road_d(w.x,w.z), a=fabs(d); int oct=clamp(int(9-log2(max(dist,1.f)/110)),4,9);
    float e=max(.12f,dist*.0011f), h0=terrain(w.x,w.z,oct); float3 N=normalize(float3(h0-terrain(w.x+e,w.z,oct),e,h0-terrain(w.x,w.z+e,oct)));
    float macro=fbm(w.x*.021f,w.z*.021f,3), med=fbm(w.x*.19f+4,w.z*.19f,3); GB o;
    float2 p=w.xz; if(N.y<.72f){ float3 k=fabs(N); p=k.x>k.z?w.zy:w.xy; }
    // grass, earth, rock; two scales of each so the pattern doesn't repeat
    Mat gr=layer(T[3],T[4],T[5],p*.31f), g2=layer(T[3],T[4],T[5],p*.047f+.37f); float far=mix(.45f,.92f,smoothstep(40.f,320.f,dist)); gr.a=mix(gr.a,g2.a,far);
    gr.a=mix(gr.a*float3(1.28,1.12,.70),gr.a*float3(1.55,1.27,.76),saturate(.5f+macro*2.2f));                 // late-summer grass
    Mat ea=layer(T[6],T[7],T[8],p*.27f), e2=layer(T[6],T[7],T[8],p*.039f+.2f); ea.a=mix(ea.a,e2.a,far); ea.a=mix(ea.a,float3(dot(ea.a,float3(.4,.4,.2))),.55f)*float3(1.12,1.0,.80);
    Mat ro=layer(T[9],T[10],T[11],p*.12f), r2=layer(T[9],T[10],T[11],p*.021f); ro.a=mix(ro.a,r2.a,far); ro.a=mix(ro.a,float3(dot(ro.a,float3(.3,.5,.2))),.8f)*float3(1.22,1.08,.90); ro.n=ro.n+r2.n*float3(1,1,0);
    float slope=1-N.y; Mat m=mixm(gr,ea,saturate(smoothstep(.24f,.50f,slope+med*.30f+macro*.15f)*.8f+smoothstep(9.f,5.6f,a+med*3)*.95f));
    m=mixm(m,ro,smoothstep(.36f,.52f,slope+med*.14f)); 
    { float sc=smoothstep(.60f,.70f,vnoise(w.x*.23f,w.z*.23f)*.6f+vnoise(w.x*.05f+3,w.z*.05f)*.45f)*smoothstep(12.f,40.f,a)*smoothstep(60.f,170.f,dist)*smoothstep(.45f,.3f,slope); m.a=mix(m.a,float3(.085,.088,.038)*(0.7f+.8f*vnoise(w.x*.9f,w.z*.9f)),sc*.8f); }   // scrub, seen from far away
    float shore=smoothstep(4.5f,1.2f,w.y+macro*3); m.a=mix(m.a,mix(float3(.50,.41,.29),float3(.21,.165,.115),smoothstep(1.1f,.25f,w.y)),shore*smoothstep(.45f,.2f,slope)); m.r=mix(m.r,mix(.95f,.35f,smoothstep(.9f,.2f,w.y)),shore); 
    float coat=0;
    float edge=ROAD_HALF+(vnoise(w.z*2.1f,1)-.5f)*.35f+(vnoise(w.z*9,5)-.5f)*.16f, road=smoothstep(edge+.05f,edge-.05f,a);
    if(road>0){
        Mat r=layer(T[0],T[1],T[2],w.xz*.42f), q=layer(T[0],T[1],T[2],w.xz*.061f+.13f); r.a=mix(r.a,q.a,.4f); float l=dot(r.a,float3(.33)); r.a=mix(r.a,float3(l),.55f)*1.05f; r.n.xy*=.8f;
        float lane=fabs(a-1.85f), worn=smoothstep(.34f,.0f,fabs(lane-.72f)); r.a*=1-.20f*worn; r.r=r.r-.10f*worn;                         // polished wheel tracks
        r.a*=1-.30f*smoothstep(.45f,.0f,lane)*smoothstep(-.1f,.3f,fbm(w.x*.4f,w.z*.07f,3)+.1f);                                          // oil line in the middle of each lane
        float patchy=smoothstep(.56f,.58f,vnoise(w.z*.045f,floor(d/3.7f)+9)); r.a*=1-.28f*patchy; r.r-=.05f*patchy;                    // repairs
        float2 cp=float2(w.x*.55f,w.z*.55f)+2*float2(fbm(w.x*.9f,w.z*.9f,3),fbm(w.x*.9f+9,w.z*.9f,3)); float cr=fabs(vnoise(cp.x,cp.y*.35f)-.5f); float crack=smoothstep(.011f,.004f,cr)*smoothstep(.45f,.6f,vnoise(w.x*.05f,w.z*.03f))*(1-patchy)*smoothstep(60.f,20.f,dist); r.a*=1-.72f*crack; r.r=mix(r.r,.45f,crack*.6f);
        float aa=max(fwidth(d),.004f), wearN=saturate(.78f+1.3f*fbm(w.x*5,w.z*5,3)+.5f*med); 
        float yel=smoothstep(.055f+aa,.055f-aa,fabs(a-.12f)), whi=smoothstep(.065f+aa,.065f-aa,fabs(a-3.75f)), paint=max(yel,whi)*wearN;
        r.a=mix(r.a,yel>whi?float3(.70,.40,.045):float3(.68,.66,.60),paint*.92f); r.r=mix(r.r,.52f,paint); r.n=mix(r.n,float3(0,0,1),paint*.4f);
        float dirt=smoothstep(4.2f,5.6f,a+med*1.6f); r.a=mix(r.a,ea.a*.8f,dirt*.65f); r.r=mix(r.r,.95f,dirt);
        r.r=clamp(r.r,.38f,1.f); m=mixm(m,r,road); }
    m.n=normalize(float3(m.n.xy*smoothstep(260.f,20.f,dist)*(road>.5?.75f:1.3f),max(m.n.z,.2f)));
    float3 t=normalize(cross(N,float3(0,0,1))), b=cross(t,N); N=normalize(t*m.n.x+b*m.n.y+N*m.n.z);
    o.albedo=float4(sqrt(saturate(m.a)),m.ao); o.normal=float4(N,clamp(m.r,.06f,1.f)); o.mat=float4(0,coat,0,0); o.vel=velocity(v.cur,v.prv); return o;
}

// ================= sea
vertex VO water_vs(uint id [[vertex_id]], constant Frame&f [[buffer(0)]]) { float2 q=float2((0x32>>id)&1,(0x2C>>id)&1)*2-1; float3 w=float3(f.eye.x+q.x*9000,0,f.eye.z+q.y*9000); VO o={}; o.pos=f.viewProj*float4(w,1); o.w=w; o.cur=f.viewProjNJ*float4(w,1); o.prv=f.prevViewProjNJ*float4(w,1); return o; }
static float waveH(float2 p,float t){ float s=0,a=.5; float2 d=float2(.8,.6); for(int i=0;i<6;i++){ s+=a*vnoise(p.x+d.x*t,p.y+d.y*t); p=float2(p.x*1.5-p.y*1.1,p.x*1.1+p.y*1.5)+11; d=float2(-d.y,d.x)*1.25; a*=.52; } return s; }
fragment GB water_fs(VO v [[stage_in]], constant Frame&f [[buffer(0)]]) {
    float3 w=v.w; float dist=distance(w,f.eye.xyz), t=f.eye.w, e=max(.25f,dist*.004f); float2 p=w.xz*.16f; float s=.16f*2.0f*smoothstep(3500.f,60.f,dist)+.05f;
    float h=waveH(p,t*.55f); float3 N=normalize(float3((h-waveH(p+float2(e*.16f,0),t*.55f))*s/(e*.16f),1,(h-waveH(p+float2(0,e*.16f),t*.55f))*s/(e*.16f)));
    float g=terrain(w.x,w.z,5), depth=max(0.f,-g); float swash=.5f+.5f*sin(t*.7f+w.z*.03f+vnoise(w.x*.05f,w.z*.05f)*5);
    float fo=smoothstep(1.5f+swash*1.1f,.1f,depth+(vnoise(w.x*.7f+t*.3f,w.z*.7f)-.5f)*1.5f)*smoothstep(.25f,.6f,vnoise(w.x*2.3f+t*.2f,w.z*2.3f)+.18f);
    float3 c=mix(float3(.030,.095,.105),float3(.006,.022,.034),saturate(depth/6)); GB o; c=mix(c,float3(.75),fo*.85f);
    o.albedo=float4(sqrt(c),1); o.normal=float4(N,mix(clamp(.07f+dist*.00009f,.07f,.24f),.8f,fo)); o.mat=float4(0,0,0,.5f); o.vel=velocity(v.cur,v.prv); return o;
}

// ================= grass blades, grown on the GPU
struct GrassU { float2 centre; float cell; int side; float hgt, wid; float inner, outer; };
struct Blade { packed_float3 p; float H; float wid, r0, r1, n2; };
kernel void grass_place(uint2 g [[thread_position_in_grid]], constant Frame&f [[buffer(0)]], constant GrassU&u [[buffer(1)]], device Blade*B [[buffer(2)]], device atomic_uint*args [[buffer(3)]], constant uint&cap [[buffer(4)]]) {
    int2 c=int2(floor(u.centre/u.cell))+int2(g)-u.side/2; float r0=h01(c.x,c.y), r1=h01(c.x+7919,c.y); float2 p=(float2(c)+float2(r0,r1))*u.cell; float dc=distance(p,f.eye.xz); if(dc<u.inner||dc>u.outer) return;
    float4 q=f.viewProjNJ*float4(p.x,f.eye.y-1,p.y,1); if(q.w<.2f&&dc>3) return; if(dc>3&&fabs(q.x)>q.w*1.08f+1) return;
    float d=fabs(road_d(p.x,p.y)), n=vnoise(p.x*.33f,p.y*.33f), n2=vnoise(p.x*.06f+5,p.y*.06f), r2=h01(c.x,c.y+104729), r3=h01(c.x+31,c.y+977); if(d<5.75f+r2*.9f+n*.7f) return;
    float dens=smoothstep(.20f,.58f,n*.6f+n2*.5f)*smoothstep(5.5f,8.5f,d)+.12f; if(r3>dens) return;
    float y=terrain(p.x,p.y,8); if(y<2.6f) return; float sl=fabs(terrain(p.x+.8f,p.y,5)-terrain(p.x-.8f,p.y,5)); if(sl>1.5f) return;
    float H=u.hgt*(.45f+.75f*r2)*(.55f+.9f*n2)*smoothstep(u.outer,u.outer*.8f,dc)*smoothstep(5.5f,8.f,d+.9f); uint k=atomic_fetch_add_explicit(&args[1],1,memory_order_relaxed); if(k<cap){ B[k].p=float3(p.x,y,p.y); B[k].H=H; B[k].wid=u.wid; B[k].r0=r0; B[k].r1=r1; B[k].n2=n2; }
}
kernel void grass_args(device uint*a [[buffer(0)]], constant uint&cap [[buffer(1)]], uint i [[thread_position_in_grid]]) { a[0]=7; a[1]=min(a[1],cap); a[2]=0; a[3]=0; }
vertex VO grass_vs(uint id [[vertex_id]], uint in [[instance_id]], constant Frame&f [[buffer(0)]], const device Blade*B [[buffer(1)]]) {
    Blade b=B[in]; float3 g=b.p; float r2=fract(b.r0*17.3f+b.r1*5.1f), r3=fract(b.r0*9.7f+b.r1*31.7f), k=float(id/2)/3, side=(id&1)?1:-1; if(id==6){ k=1; side=0; }
    float an=b.r1*6.283f; float3 rt=float3(cos(an),0,sin(an)), fw=float3(-rt.z,0,rt.x); float t=f.eye.w, gust=vnoise(g.x*.09f+t*1.1f,g.z*.09f+t*.5f), sway=(gust-.35f)*.55f+sin(t*5+b.r0*30)*.05f, bend=.15f+.5f*r3;
    float3 P=g+rt*side*b.wid*(1-k*.75f)+fw*bend*b.H*k*k+float3(.8,0,.35)*sway*b.H*k*k; P.y+=b.H*k*(1-.25f*bend*k); VO o={}; o.pos=f.viewProj*float4(P,1); o.w=P; o.n=normalize(float3(0,1,0)*.75f+fw*-.35f+rt*side*.45f); o.cur=f.viewProjNJ*float4(P,1); o.prv=f.prevViewProjNJ*float4(P,1);
    float3 dry=mix(float3(.58,.45,.215),float3(.43,.365,.145),saturate(b.n2*1.6f-.4f)); dry=mix(dry,float3(.22,.255,.08),step(.84f,b.r0)); o.col=float4(dry*(.34f+.82f*k)*(.75f+.5f*r2),1); o.fade=mix(.35f,1.f,k); return o;
}
fragment GB grass_fs(VO v [[stage_in]]) { return {float4(sqrt(v.col.rgb),v.fade),float4(normalize(v.n),.62f),float4(0,0,.75f,0),velocity(v.cur,v.prv)}; }

// ================= models
struct Xf { float3 p,q,n; };
static Xf posed(Vtx v,constant Obj&o,constant float4x4*J,constant float4x4*K){ float3 p=float3(v.p), n=float3(v.n), q=p; if(o.skinned){ float4 w=float4(v.wt)/255; p+=0; float4 a=0,b=0; float3 c=0; for(int i=0;i<4;i++){ a+=J[v.jn[i]]*float4(p,1)*w[i]; b+=K[v.jn[i]]*float4(p,1)*w[i]; c+=(J[v.jn[i]]*float4(n,0)).xyz*w[i]; } p=a.xyz; q=b.xyz; n=c; } return {(o.model*float4(p,1)).xyz,(o.prev*float4(q,1)).xyz,normalize((o.model*float4(n,0)).xyz)}; }
vertex VO mesh_vs(uint id [[vertex_id]], constant Frame&f [[buffer(0)]], constant Obj&ob [[buffer(1)]], const device Vtx*V [[buffer(2)]], constant float4x4*J [[buffer(3)]], constant float4x4*K [[buffer(4)]]) {
    Vtx v=V[id]; Xf x=posed(v,ob,J,K); VO o; o.pos=f.viewProj*float4(x.p,1); o.w=x.p; o.n=x.n; o.b=float3(v.p); o.cur=f.viewProjNJ*float4(x.p,1); o.prv=f.prevViewProjNJ*float4(x.q,1); o.uv=v.uv; float4 c=float4(v.col)/255; o.col=float4(c.rgb*c.rgb,c.a)*ob.tint; o.mr=float4(v.mr)/255; o.fade=1; return o;
}
vertex ShO mesh_sh(uint id [[vertex_id]], constant float4x4&m [[buffer(0)]], constant Obj&ob [[buffer(1)]], const device Vtx*V [[buffer(2)]], constant float4x4*J [[buffer(3)]]) { Vtx v=V[id]; Xf x=posed(v,ob,J,J); return {m*float4(x.p,1),v.uv,1}; }
static float3 place(float3 p,Inst i){ float c=cos(i.rot.x),s=sin(i.rot.x); p=float3(p.x*c+p.z*s,p.y,-p.x*s+p.z*c); return p; }
vertex VO inst_vs(uint id [[vertex_id]], uint in [[instance_id]], constant Frame&f [[buffer(0)]], constant Obj&ob [[buffer(1)]], const device Vtx*V [[buffer(2)]], const device Inst*I [[buffer(3)]]) {
    Vtx v=V[id]; Inst i=I[in]; float3 p=place(float3(v.p)*i.posScale.w,i)+i.posScale.xyz; if(ob.kind==2){ float t=f.eye.w; p.xz+=float2(.8,.35)*sin(t*2.3f+p.x+p.y*2)*.018f*max(0.f,float(v.p.y))*i.posScale.w; }
    VO o; o.pos=f.viewProj*float4(p,1); o.w=p; o.n=normalize(place(float3(v.n),i)); o.b=float3(v.p); o.cur=f.viewProjNJ*float4(p,1); o.prv=f.prevViewProjNJ*float4(p,1); o.uv=v.uv; float4 c=float4(v.col)/255; o.col=float4(c.rgb*c.rgb,c.a)*ob.tint; o.col.rgb*=.75f+.5f*i.rot.w; o.mr=float4(v.mr)/255; o.fade=1; return o;
}
vertex ShO inst_sh(uint id [[vertex_id]], uint in [[instance_id]], constant float4x4&m [[buffer(0)]], constant Obj&ob [[buffer(1)]], const device Vtx*V [[buffer(2)]], const device Inst*I [[buffer(3)]]) { Vtx v=V[id]; Inst i=I[in]; return {m*float4(place(float3(v.p)*i.posScale.w,i)+i.posScale.xyz,1),v.uv,1}; }
fragment void sh_fs(ShO v [[stage_in]], constant Obj&ob [[buffer(1)]], texture2d<float> B [[texture(0)]]) { if((ob.tex&1)&&ob.kind==2&&B.sample(smpR,v.uv).a<.35f) discard_fragment(); }

fragment GB mesh_fs(VO v [[stage_in]], bool front [[front_facing]], constant Frame&f [[buffer(0)]], constant Obj&ob [[buffer(1)]], texture2d<float> B [[texture(0)]], texture2d<float> Nt [[texture(1)]], texture2d<float> M [[texture(2)]]) {
    float3 V=normalize(f.eye.xyz-v.w), N=normalize(v.n); if(dot(N,V)<-.15f) N=-N; float3 c=v.col.rgb; float metal=v.mr.x, rough=v.mr.y, coat=v.mr.z, ao=1, trans=0;
    if(ob.tex&1){ float4 s=B.sample(smpR,v.uv); if(ob.kind==2){ if(s.a<.35f) discard_fragment(); trans=.6f; } c*=s.rgb; }
    if(ob.tex&4){ float3 m=M.sample(smpR,v.uv).rgb; ao=ob.kind==3?1:m.r; rough=m.g; metal=m.b; }
    if(ob.tex&2){ float3 dp1=dfdx(v.w),dp2=dfdy(v.w); float2 d1=dfdx(v.uv),d2=dfdy(v.uv); float3 q2=cross(dp2,N),q1=cross(N,dp1); float3 T=q2*d1.x+q1*d2.x, Bt=q2*d1.y+q1*d2.y; float im=rsqrt(max(max(dot(T,T),dot(Bt,Bt)),1e-20f)); float3 n=nmap(Nt.sample(smpR,v.uv).rgb); N=normalize(T*im*n.x+Bt*im*n.y+N*n.z); }
    if(ob.kind==1){                                  // racing leathers, painted on the rider by body position (cm)
        float3 p=v.b; float ax=fabs(p.x), arm=step(20,ax)*step(120,p.y); float3 blk=float3(.013), red=float3(.42,.012,.010), whi=float3(.62,.60,.57); c=blk*1.5f; rough=.50f; coat=0;
        float up=smoothstep(.4f,-.4f,fabs(p.y-128-ax*.55f)-6), st=smoothstep(.3f,-.3f,fabs(p.y-128-ax*.55f)-7.4f); if(!arm&&p.y>104){ c=mix(c,whi,st); c=mix(c,red,up); if(ax<4.5f&&p.z<0) c=mix(c,red,step(136,p.y)); }
        if(arm){ float band=smoothstep(.3f,-.3f,fabs(ax-33)-3.4f), b2=smoothstep(.3f,-.3f,fabs(ax-33)-4.4f); c=mix(c,whi,b2); c=mix(c,red,band); if(p.z<-2&&ax>40&&ax<62) c=mix(c,red,.0f); if(ax>69){ c=float3(.018); rough=.55f; } }
        if(p.y<100&&p.y>14){ float sx=smoothstep(.4f,-.4f,fabs(p.z+1)-2.2f)*step(9,ax)*step(56,p.y); c=mix(c,red,sx); float knee=smoothstep(8,6.5,length(float2(p.y-50,(ax-9)*1.4f)))*step(2,p.z); c=mix(c,float3(.03),knee); rough=mix(rough,.6f,knee); }
        if(p.y<=14*1.9f){ c=float3(.012); rough=.35f; }
        float s1=fabs(fract(p.y*.115f+.2f)-.5f); float seam=smoothstep(.022f,.006f,s1)*step(30,p.y); c*=1-.6f*seam;
        float e=.35f; float3 q=p*float3(.30,.22,.30); auto W=[&](float3 z){ return vnoise(z.x+z.z*1.7f,z.y*1.6f+z.z)*1.0f+.35f*vnoise(z.x*3.1f+z.z*2,z.y*4.3f); }; float h=W(q); float3 g=float3(W(q+float3(e,0,0))-h,W(q+float3(0,e,0))-h,W(q+float3(0,0,e))-h)/e; N=normalize(N-.055f*g);
        float gr=vnoise(p.x*9+p.z*7,p.y*9); rough+=.12f*(gr-.5f); }
    return {float4(sqrt(saturate(c)),ao),float4(N,clamp(rough,.045f,1.f)),float4(metal,coat,trans,v.mr.w>.9f&&ob.kind==0?1:0),velocity(v.cur,v.prv)};
}

// ================= sky
struct FS { float4 pos [[position]]; float2 uv; };
vertex FS full_vs(uint id [[vertex_id]]) { float2 q=float2((id<<1)&2,id&2); return {float4(q*float2(2,-2)+float2(-1,1),0,1),q}; }
fragment GB sky_fs(FS v [[stage_in]], constant Frame&f [[buffer(0)]]) { float2 nd=float2(v.uv.x*2-1,1-v.uv.y*2); float4 h=f.invViewProj*float4(nd,1e-5,1); float3 d=normalize(h.xyz/h.w-f.eye.xyz); float4 p=float4(f.eye.xyz+d*1e5,1); return {0,float4(0,1,0,1),float4(0,0,0,1),velocity(f.viewProjNJ*p,f.prevViewProjNJ*p)}; }

// ================= lighting
static float shadowAt(float3 w,float3 N,constant Frame&f,depth2d_array<float> S,float ang) {
    float2 cs=float2(cos(ang),sin(ang));
    for(int i=0;i<3;i++){ float tex=(i==0?18.f:i==1?90.f:520.f)/2048; float4 p=f.shadow[i]*float4(w+N*tex*1.6f,1); float2 uv=p.xy*float2(.5,-.5)+.5; if(any(uv<.02f)||any(uv>.98f)||p.z<=0||p.z>=1) continue; float s=0; float rad=(i==0?2.4f:i==1?1.5f:1.2f)/2048;
        for(int k=0;k<10;k++){ float r=sqrt((k+.5f)/10), a=k*2.39996f; float2 o=float2(cos(a),sin(a))*r; o=float2(o.x*cs.x-o.y*cs.y,o.x*cs.y+o.y*cs.x); s+=S.sample_compare(smpSh,uv+o*rad,i,p.z+(i==2?.0012f:.0006f)); } return s/10; }
    return 1;
}
static float D(float nh,float a){ float a2=a*a,d=nh*nh*(a2-1)+1; return a2/(PI*d*d); }
static float Vis(float nv,float nl,float a){ float k=a*.5f; return .25f/((nv*(1-k)+k)*(nl*(1-k)+k)); }
static float3 envBRDF(float3 F0,float r,float nv){ float4 c0=float4(-1,-.0275,-.572,.022),c1=float4(1,.0425,1.04,-.04),q=r*c0+c1; float a=min(q.x*q.x,exp2(-9.28f*nv))*q.x+q.y; float2 ab=float2(-1.04,1.04)*a+q.zw; return F0*ab.x+ab.y; }
static float3 envSpec(texture2d<float> E,float3 r,float rough,float rot){ return E.sample(smpSky,dirUV(r,rot),level(rough*5)).rgb; }
fragment float4 light_fs(FS v [[stage_in]], constant Frame&f [[buffer(0)]], texture2d<float> G0 [[texture(0)]], texture2d<float> G1 [[texture(1)]], texture2d<float> G2 [[texture(2)]], depth2d<float> Z [[texture(3)]], depth2d_array<float> S [[texture(4)]], texture2d<float> sky [[texture(5)]], texture2d<float> E [[texture(6)]], texture2d<float> Ed [[texture(7)]]) {
    uint2 px=uint2(v.pos.xy); float z=Z.read(px); float2 nd=float2(v.uv.x*2-1,1-v.uv.y*2); float rot=f.sun.w; float3 L=f.sun.xyz; float4 h=f.invViewProj*float4(nd,max(z,1e-6f),1); float3 w=h.xyz/h.w, V=normalize(f.eye.xyz-w), vd=-V; float sd=saturate(dot(vd,L));
    float3 glow=f.sunCol.rgb*(.012f*pow(sd,24.f)+.05f*pow(sd,350.f));
    float3 fogc=mix(Ed.sample(smpSky,dirUV(normalize(float3(vd.x,.22,vd.z)),rot)).rgb,E.sample(smpSky,dirUV(normalize(float3(vd.x,max(vd.y,.05f),vd.z)),rot),level(4)).rgb,.65f);
    if(z==0){ float3 s=min(sky.sample(smpSky,dirUV(vd,rot),level(0)).rgb,40.f); s=mix(s,fogc,smoothstep(.09f,-.01f,vd.y)*.75f); return float4(s+glow,1); }
    float4 a4=G0.read(px),n4=G1.read(px),m4=G2.read(px); float3 alb=a4.rgb*a4.rgb, N=normalize(n4.xyz); float rough=n4.w, metal=m4.x, coat=m4.y, trans=m4.z; float dist=distance(w,f.eye.xyz), nv=max(dot(N,V),.04f), nl=saturate(dot(N,L)); float nz=ign(v.pos.xy,f.jitter.z);
    // ambient occlusion and a short contact shadow, both from the depth buffer
    float occ=0; float eyeZ=dot(w-f.eye.xyz,f.fwd.xyz); if(dist<140){ const int K=10; for(int i=0;i<K;i++){ float u=(i+nz)/K, an=i*2.39996f+nz*6.283f, y=1-u*.92f, s=sqrt(1-y*y); float3 t=normalize(cross(N,fabs(N.y)<.9f?float3(0,1,0):float3(1,0,0))),b=cross(N,t); float R=(i&1)?.28f:1.1f; float3 q=w+N*.012f+(t*cos(an)*s+b*sin(an)*s+N*y)*R*(.25f+.75f*fract(u*7.3f+nz)); float4 c=f.viewProj*float4(q,1); float2 uv=c.xy/c.w*float2(.5,-.5)+.5; if(any(uv<0)||any(uv>1)) continue; float zz=Z.sample(smpC,uv); float dz=dot(q-f.eye.xyz,f.fwd.xyz)-.1f/max(zz,1e-6f); occ+=step(.012f+eyeZ*.0012f,dz)*smoothstep(R*2.2f,R*.6f,dz); } occ/=K; }
    float ao=a4.a*saturate(1-1.15f*occ);
    float sh=shadowAt(w,N,f,S,nz*6.283f); if(sh>0&&dist<60&&(nl>0||trans>0)){ float len=.10f+dist*.012f; for(int i=1;i<=8;i++){ float3 q=w+N*.006f+L*len*(i-.5f+nz*.5f)/8; float4 c=f.viewProj*float4(q,1); float2 uv=c.xy/c.w*float2(.5,-.5)+.5; float dz=dot(q-f.eye.xyz,f.fwd.xyz)-.1f/max(Z.sample(smpC,uv),1e-6f); if(dz>.006f+dist*.0008f&&dz<.10f+dist*.01f){ sh*=trans>0?.55f:.12f; break; } } }
    float3 F0=mix(m4.w>.4f&&m4.w<.6f?float3(.02):float3(.04),alb,metal), diff=alb*(1-metal), H=normalize(L+V); float nh=saturate(dot(N,H)), vh=saturate(dot(V,H)), a=max(rough*rough,.004f); float3 F=F0+(1-F0)*pow(1-vh,5.f);
    float3 sun=f.sunCol.rgb*sh, c=diff*Ed.sample(smpSky,dirUV(N,rot)).rgb*ao;
    c+=sun*nl*(diff/PI*(1-F)+F*min(D(nh,a)*Vis(nv,max(nl,.02f),a),60.f));
    if(m4.w>.9f) c+=alb*9;
    if(trans>0) c+=sun*alb*trans*(.10f+.9f*pow(saturate(dot(vd,L)),3.f))*.55f*ao;                     // light through leaves and grass
    float3 R=reflect(-V,N); float so=saturate(pow(nv+ao,exp2(-16*rough-1))-1+ao)*mix(1.f,.55f,saturate(occ*2)); c+=envSpec(E,R,rough,rot)*envBRDF(F0,rough,nv)*so;
    if(coat>0){ float Fc=(.04f+.96f*pow(1-nv,5.f))*coat; c=c*(1-Fc)+envSpec(E,R,.03f,rot)*Fc*so+sun*nl*coat*min(D(nh,.0035f)*Vis(nv,max(nl,.02f),.0035f)*.04f,40.f); }
    float hd=dist*exp(-max(0.f,(w.y+f.eye.y)*.5f-5)*.012f), fog=1-exp(-pow(hd*.00042f,1.15f)); c=mix(c,fogc*(1+.5f*pow(sd,6.f))+f.sunCol.rgb*.05f*pow(sd,10.f),fog);
    return float4(c+glow*fog,1);
}

// ================= after the lighting: bloom, motion blur, film look
kernel void bloom_down(texture2d<float> s [[texture(0)]], texture2d<float,access::write> o [[texture(1)]], constant int&first [[buffer(0)]], uint2 g [[thread_position_in_grid]]) { float2 r=1/float2(o.get_width(),o.get_height()), uv=(float2(g)+.5)*r; float3 c=0; float W=0; const float2 k[5]={float2(0),float2(-1,-1),float2(1,-1),float2(-1,1),float2(1,1)}; for(int i=0;i<5;i++){ float3 x=s.sample(smpC,uv+k[i]*r*.75).rgb; float w=(i?1.f:2.f); if(first){ x=min(x,60.f); w/=1+max3(x.r,x.g,x.b)*.25f; } c+=x*w; W+=w; } o.write(float4(c/W,1),g); }
kernel void bloom_up(texture2d<float> s [[texture(0)]], texture2d<float> cur [[texture(1)]], texture2d<float,access::write> o [[texture(2)]], uint2 g [[thread_position_in_grid]]) { float2 r=1/float2(o.get_width(),o.get_height()), uv=(float2(g)+.5)*r; float3 c=0; for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++) c+=s.sample(smpC,uv+float2(x,y)*r*1.6).rgb*(2-abs(x))*(2-abs(y))/16.f; o.write(float4(cur.read(g).rgb*.45f+c*.62f,1),g); }
static float3 aces(float3 c){ const float3x3 A=float3x3(float3(.59719,.07600,.02840),float3(.35458,.90834,.13383),float3(.04823,.01566,.83777)), B=float3x3(float3(1.60475,-.10208,-.00327),float3(-.53108,1.10813,-.07276),float3(-.07367,-.00605,1.07602)); c=A*c; c=(c*(c+.0245786f)-.000090537f)/(c*(.983729f*c+.4329510f)+.238081f); return saturate(B*c); }
fragment float4 post_fs(FS v [[stage_in]], constant Frame&f [[buffer(0)]], texture2d<float> C [[texture(0)]], texture2d<float> M [[texture(1)]], texture2d<float> Bl [[texture(2)]]) {
    float2 uv=v.uv, sz=f.res.xy; float nz=ign(v.pos.xy,f.jitter.z); float2 vel=M.sample(smpC,uv).xy*.16f; float len=length(vel*sz), cap=sz.y*.014f; if(len>cap) vel*=cap/len; len=min(len,cap);
    float3 c=C.sample(smpC,uv).rgb; float W=1; if(len>.8f){ int n=int(clamp(len*.5f,6.f,18.f)); for(int i=0;i<n;i++){ float t=(i+.25f+.5f*nz)/n-.5f; float2 q=uv+vel*t; float w=saturate(length(M.sample(smpC,q).xy*sz)*.16f/len*1.25f-.12f); c+=C.sample(smpC,q).rgb*w; W+=w; } } c/=W;
    { float2 px=1/sz; float3 a=C.sample(smpC,uv+float2(0,-px.y)).rgb,b=C.sample(smpC,uv+float2(0,px.y)).rgb,l=C.sample(smpC,uv+float2(-px.x,0)).rgb,r=C.sample(smpC,uv+float2(px.x,0)).rgb; auto t=[](float3 x){ return x/(1+max3(x.r,x.g,x.b)); }; float3 A=t(a),B=t(b),L=t(l),Q=t(r),E=t(c); float3 mn=min(min(min(A,B),min(L,Q)),E), mx=max(max(max(A,B),max(L,Q)),E); float3 amt=sqrt(saturate(min(mn,1-mx)/max(mx,1e-4f))); float k=-.19f*saturate(1.2f-len*.1f); float g=amt.g*k; E=saturate((E+(A+B+L+Q)*g)/(1+4*g)); c=E/max(1-max3(E.r,E.g,E.b),1e-3f); }
    c=mix(c,Bl.sample(smpC,uv).rgb,.055f); float2 q=uv-.5; c*=1-.55f*dot(q,q)*1.25f; c=aces(c*1.08f); c=mix(float3(dot(c,float3(.2126,.7152,.0722))),c,1.06f);
    float gr=h01(int(v.pos.x)+int(f.jitter.z)*37,int(v.pos.y)+int(f.jitter.z)*91)-.5f; c=sqrt(c); c=max(c+gr*.014f,0.f); return float4(c*c,1);
}

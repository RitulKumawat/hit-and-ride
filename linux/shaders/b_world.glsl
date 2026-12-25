// rings where raindrops hit standing water
float2 rings(float2 p,float t){ float2 g=float2(0); for(int k=0;k<2;k++){ float2 q=p*(k==1?3.1f:2.2f)+k*7.3f, c=floor(q), u=fract(q)-.5f; float h=h01(int(c.x)+k*331,int(c.y)), ph=fract(t*(.9f+.5f*h)+h*7), r=ph*.42f; float2 o=(float2(h01(int(c.x)+9,int(c.y)+k),h01(int(c.x),int(c.y)+17+k))-.5f)*.16f; float d=length(u-o), w=sin((d-r)*62)*smoothstep(.09f,.0f,fabs(d-r))*(1-ph)*(1-ph); g+=(u-o)/max(d,.01f)*w; } return g; }
// ================= ground materials, shared by the hills and the roadside
struct Mat { float3 a, dn; float ao, r; };                   // colour, how far to tip the normal, occlusion, roughness
Mat mixm(Mat a,Mat b,float t){ return Mat(mix(a.a,b.a,t),mix(a.dn,b.dn,t),mix(a.ao,b.ao,t),mix(a.r,b.r,t)); }
// a photo texture that stays sharp: its size on the ground grows with distance, in steps that melt into each other
Mat photo(int k,float2 p,float2 dx,float2 dy,float base,float dist,float lb,int side){
    float l=clamp(log2(max(dist,1.f)/26.f),0.f,6.f), fl=floor(l), fr=smoothstep(.34f,.66f,l-fl), s0=base*exp2(-fl), s1=s0*.5f, g=exp2(lb); float2 u0=p*s0+fl*.37f, u1=p*s1+(fl+1)*.37f;
    float3 a; float4 q; if(fr<.99f){  a=textureGrad(sampler2D(TEX(k*2),smpG),u0,dx*s0*g,dy*s0*g).rgb; q=textureGrad(sampler2D(TEX(k*2+1),smpG),u0,dx*s0*g,dy*s0*g); if(fr>.01f){  a=mix(a,textureGrad(sampler2D(TEX(k*2),smpG),u1,dx*s1*g,dy*s1*g).rgb,fr); q=mix(q,textureGrad(sampler2D(TEX(k*2+1),smpG),u1,dx*s1*g,dy*s1*g),fr); } } else {  a=textureGrad(sampler2D(TEX(k*2),smpG),u1,dx*s1*g,dy*s1*g).rgb; q=textureGrad(sampler2D(TEX(k*2+1),smpG),u1,dx*s1*g,dy*s1*g); }
    float2 n=q.xy*2-1; float3 dn=side==0?float3(n.x,0,-n.y):side==1?float3(0,n.y,n.x):float3(n.x,n.y,0); return Mat(a,dn,q.w,q.z);
}
void add(inout Mat m,Mat q,float t){ m.a+=q.a*t; m.dn+=q.dn*t; m.ao+=q.ao*t; m.r+=q.r*t; }
Mat cliff(float3 w,float3 dx,float3 dy,float3 N,float base,float dist,float lb){        // rock faces need the photo from the side
    float3 k=pow(fabs(N),float3(6)); k/=k.x+k.y+k.z; Mat m=Mat(float3(0),float3(0),0,0);
    if(k.y>.04f) add(m,photo(3,w.xz,dx.xz,dy.xz,base,dist,lb,0),k.y);
    if(k.x>.04f) add(m,photo(3,float2(w.z,-w.y),float2(dx.z,-dx.y),float2(dy.z,-dy.y),base,dist,lb,1),k.x);
    if(k.z>.04f) add(m,photo(3,float2(w.x,-w.y),float2(dx.x,-dx.y),float2(dy.x,-dy.y),base,dist,lb,2),k.z);
    float s=(k.y>.04f?k.y:0)+(k.x>.04f?k.x:0)+(k.z>.04f?k.z:0); m.a/=s; m.dn/=s; m.ao/=s; m.r/=s; return m;
}
// what grows where: one answer for the ground colours, the grass, the shrubs and the trees
struct Cover { float shrub, tree, rock, dry; };
Cover coverOf(float3 n1,float3 n2,float3 n3,float y,float slope,float4 inf){     // three noise pictures: 53 m, 411 m and 6 m wide
    float rd=inf.r*RD_MAX, hollow=inf.g*2-1, soil=inf.b*2-1, macro=n2.r*2-1, med=n1.g*2-1, med2=n1.r*2-1, fine=n3.b*2-1, edge=FRAME.roadc.x+VERGE; int biome=int(FRAME.roadc.z); Cover c={0,0,0,0};
    if(biome==COAST){ float cr=n3.r*2-1; c.rock=smoothstep(.10f,.20f,slope*.9f+med*.11f+med2*.10f+cr*.13f-soil*.05f-.02f)*smoothstep(edge+4,edge+12,rd); c.dry=smoothstep(-.18f,.38f,med*.75f+macro*.55f+.10f*fine-hollow*.10f)*smoothstep(150.f,60.f,y)*.95f;
        c.shrub=(1-c.dry*.9f)*(1-c.rock*.62f)*smoothstep(edge+1.0f,edge+5.5f,rd+med2*2.5f)*smoothstep(3.6f,8.f,y)*.95f; c.tree=(smoothstep(.02f,.34f,med2*.8f-macro*.35f+hollow*.10f)*.34f+.022f)*smoothstep(edge+5,edge+16,rd)*smoothstep(7.f,16.f,y)*(1-c.rock*.45f); }
    if(biome==ALPINE){ float snow=smoothstep(125.f,185.f,y+med*22+macro*20); c.rock=smoothstep(.24f,.38f,slope+med*.12f+fine*.05f-soil*.08f); c.dry=smoothstep(-.10f,.30f,med*.8f+macro*.4f); c.tree=saturate(smoothstep(-.42f,.10f,med2*.55f-macro*.6f+hollow*.12f)*.86f+.03f)*smoothstep(edge+3.5f,edge+12,rd+med*4)*(1-c.rock*.7f)*(1-snow)*smoothstep(1.5f,4.f,y); c.shrub=(.10f+.50f*smoothstep(.0f,.3f,med))*smoothstep(edge+1.2f,edge+5,rd)*(1-c.rock)*(1-snow)*smoothstep(1.5f,3.f,y); }
    if(biome==DESERT){ c.rock=smoothstep(.16f,.28f,slope+med*.08f+fine*.04f-soil*.06f); c.dry=1; c.shrub=(.05f+.34f*smoothstep(-.05f,.35f,med+macro*.4f-hollow*.2f))*smoothstep(edge+.6f,edge+3,rd)*(1-c.rock*.9f); c.tree=.030f*smoothstep(edge+3,edge+9,rd)*(1-c.rock)*smoothstep(-.1f,.3f,med2); }
    return c; }
Cover coverAt(float2 p,float y,float slope,float4 inf,texture2D Nz){ return coverOf(textureLod(sampler2D(Nz,smpR),p/53,0).rgb,textureLod(sampler2D(Nz,smpR),p.yx/411,0).rgb,textureLod(sampler2D(Nz,smpR),p/6.1f,0).rgb,y,slope,inf); }
// thousands of round bushes seen from far away, painted once into a picture: slope of the leaves, height, and which ones go first when it thins out
void canopy(inout Mat m,float3 w,float2 dx,float2 dy,float dens,float amt,float3 green,float3 olive,texture2D Cn){
    if(amt*dens<.01f) return; float4 a=textureGrad(sampler2D(Cn,smpG),w.xz/71,dx/71,dy/71), b=textureGrad(sampler2D(Cn,smpG),float2(w.z,-w.x)/113+.37f,float2(dx.y,-dx.x)/113,float2(dy.y,-dy.x)/113), k=a.a<b.a?a:b; float on=smoothstep(k.a-.10f,k.a+.10f,dens*1.05f)*smoothstep(.02f,.16f,k.b)*amt; float2 L=normalize(FRAME.sun.xz)*1.5f; float hs=textureGrad(sampler2D(Cn,smpG),(w.xz+L)/71,dx/71,dy/71).b, sh=saturate(1-(hs-a.b)*1.2f);
    float2 n=k.xy*2-1; float3 c=mix(green,olive,fract(k.a*7.3f))*(.34f+.95f*k.b)*(.55f+.45f*sh); m.a=mix(m.a*(1-.45f*dens*amt),c,on); m.dn=mix(m.dn,float3(n.x,0,n.y)*1.25f,on); m.ao=mix(m.ao,.30f+.70f*k.b,on); m.r=mix(m.r,.75f,on); }
Mat grey(Mat m,float t,float3 tint){ m.a=mix(m.a,(float3(lum(m.a))),t)*tint; return m; }
#ifdef STAGE_FS
Mat groundMat(float3 w,float3 N,float4 inf,float dist,texture2D Nz,texture2D Cn){
    const float3 dwx=dfdx(w),dwy=dfdy(w); const float2 dx=dwx.xz,dy=dwy.xz; const float fp=(length(dwx)+length(dwy))*.35f*1024; float rd=inf.r*RD_MAX, hollow=inf.g*2-1, soil=inf.b*2-1, lb=FRAME.roadc.w, edge=FRAME.roadc.x; int biome=int(FRAME.roadc.z);
    float3 n1=textureGrad(sampler2D(Nz,smpR),w.xz/53,dx/53,dy/53).rgb*2-1, n2=textureGrad(sampler2D(Nz,smpR),w.zx/411,dx.yx/411,dy.yx/411).rgb*2-1, n3=textureGrad(sampler2D(Nz,smpR),w.xz/6.1f,dx/6.1f,dy/6.1f).rgb*2-1; float macro=n2.r, med=n1.g, fine=n3.b, slope=1-N.y;
    Mat m;
    float bare=saturate(smoothstep(.17f,.36f,slope+med*.10f+macro*.05f-soil*.10f)*.85f+smoothstep(edge+3.0f,edge+.5f,rd+med*1.5f+fine*.8f));
    Cover cv=coverOf(n1,n2,n3,w.y,slope,inf); float under=cv.shrub*(.55f+.45f*fine);
    if(biome==COAST){
        Mat gr=photo(1,w.xz,dx,dy,.36f,dist,lb,0); float l=lum(gr.a)/.19f;                                                             // the photo gives the grain, we give the colour
        gr.a=mix(float3(.150,.148,.052),float3(.300,.205,.082),saturate(cv.dry*.8f+.22f+.25f*fine))*mix(1.f,l,.85f)*(.88f+.30f*med+.12f*fine); gr.a=mix(gr.a,float3(.070,.054,.030)*mix(1.f,l,.6f),under*.85f);      // dead leaves and earth under the bushes
        m=gr; if(bare>.01f){ Mat ea=grey(photo(2,w.xz,dx,dy,.30f,dist,lb,0),.35f,float3(.86,.76,.64)); ea.a*=.80f; m=mixm(m,ea,bare); }
        if(cv.rock>.01f){ Mat ro=grey(cliff(w,dwx,dwy,N,.115f,dist,lb),.72f,float3(1.30,1.16,1.05)); ro.a*=.80f+.30f*macro+.22f*hollow+.30f*fine; ro.dn*=2.0f; m=mixm(m,ro,cv.rock); }
        canopy(m,w,dx,dy,cv.shrub,smoothstep(170.f,390.f,dist),float3(.036,.044,.017),float3(.066,.062,.026),Cn);
        float shore=smoothstep(4.2f,1.4f,w.y+med*1.1f)*smoothstep(.40f,.2f,slope), wetS=smoothstep(1.0f,.25f,w.y); m.a=mix(m.a,mix(float3(.40,.32,.22),float3(.15,.115,.080),wetS)*(.9f+.2f*fine),shore); m.r=mix(m.r,mix(.95f,.28f,wetS),shore); m.dn*=1-.7f*shore;
        if(cv.rock>.2f&&w.y<3.5f) { float k=smoothstep(3.2f,.8f,w.y+fine*.6f)*cv.rock; m.a*=1-.55f*k; m.r=mix(m.r,.3f,k); }                 // rocks wet from the sea
    }
    else if(biome==DESERT){                                                                                                                       // sand, cracked flats, and rock in layers: every layer was once the bottom of a sea
        Mat sa=photo(1,w.xz,dx,dy,.30f,dist,lb,0); float l=lum(sa.a)/.20f; sa.a=mix(float3(.46,.235,.105),float3(.56,.33,.165),saturate(.5f+.6f*macro+.3f*med))*mix(1.f,l,.75f)*(.92f+.16f*fine); sa.r=.93f; m=sa;
        float flats=smoothstep(.10f,.32f,med*.8f-macro*.5f-hollow*.2f)*smoothstep(.10f,.05f,slope)*smoothstep(edge+2,edge+8,rd); if(flats>.01f){ Mat cr=photo(2,w.xz,dx,dy,.22f,dist,lb,0); cr.a=mix(cr.a,float3(.50,.29,.155)*lum(cr.a)/.21f,.55f); m=mixm(m,cr,flats*.85f); }
        float grit=smoothstep(edge+2.6f,edge+.4f,rd+med*1.3f+fine*.9f); m.a*=1-.24f*grit;
        if(cv.rock>.01f){ Mat ro=cliff(w,dwx,dwy,N,.075f,dist,lb); float g=lum(ro.a)/.17f, y=w.y+med*2.2f+macro*7+fine*.35f; float b1=textureLod(sampler2D(Nz,smpR),float2(y/61,.13f),max(0.f,log2(fp/61.f))).g, b2=textureLod(sampler2D(Nz,smpR),float2(y/17,.57f),max(0.f,log2(fp/17.f))).r, b3=textureLod(sampler2D(Nz,smpR),float2(y/5.3f,.81f),max(0.f,log2(fp/5.3f))).b; float3 c=mix(float3(.40,.150,.066),float3(.54,.255,.125),smoothstep(.36f,.62f,b1)); c=mix(c,float3(.60,.385,.225),smoothstep(.57f,.66f,b2)*.75f); c=mix(c,float3(.25,.088,.046),smoothstep(.60f,.68f,b3)*.65f);
            float drip=smoothstep(.55f,.72f,textureLod(sampler2D(Nz,smpR),float2(dot(w.xz,normalize(float2(-N.z,N.x)+1e-4f))/7.3f,w.y/90),max(0.f,log2(fp/20))).g)*smoothstep(.45f,.8f,slope); c*=1-.42f*drip; ro.a=c*mix(1.f,g,.8f)*(1+.22f*hollow); ro.dn*=2.1f; ro.r=.88f; m=mixm(m,ro,cv.rock); }
    }
    else if(biome==ALPINE){                                                                                                                       // meadow, forest floor, grey rock, snow on everything that is high and not too steep
        float snow=smoothstep(118.f,168.f,w.y+med*22+macro*20+fine*3+hollow*8)*smoothstep(.62f,.36f,slope+fine*.05f); Mat gr=photo(2,w.xz,dx,dy,.34f,dist,lb,0); float l=lum(gr.a)/.13f; gr.a=mix(float3(.085,.118,.034),float3(.165,.150,.056),saturate(cv.dry*.75f+.25f*fine+.1f))*mix(1.f,l,.8f)*(.9f+.25f*med); m=gr;
        float fl=saturate(cv.tree*1.25f); if(fl>.01f){ Mat fo=photo(1,w.xz,dx,dy,.30f,dist,lb,0); fo.a*=float3(.70,.66,.60); m=mixm(m,fo,fl*.9f); } float br=smoothstep(edge+2.4f,edge+.4f,rd+med*1.2f+fine*.8f); if(br>.01f){ Mat ea=grey(photo(1,w.xz,dx,dy,.42f,dist,lb,0),.7f,float3(1.05,1.0,.95)); m=mixm(m,ea,br); }
        if(cv.rock>.01f){ Mat ro=grey(cliff(w,dwx,dwy,N,.105f,dist,lb),.55f,float3(1.02,1.0,.98)); ro.a*=.92f+.30f*macro+.25f*hollow+.25f*fine; ro.dn*=2.0f; m=mixm(m,ro,cv.rock); }
        canopy(m,w,dx,dy,cv.tree,smoothstep(420.f,1500.f,dist),float3(.022,.036,.018),float3(.034,.046,.020),Cn);
        if(snow>.01f){ float sp=n3.r*.5f+textureGrad(sampler2D(Nz,smpR),w.xz/1.7f,dx/1.7f,dy/1.7f).g-.5f; Mat sn; sn.a=float3(.80,.83,.88)*(.95f+.07f*fine); sn.dn=float3(n1.r*.10f+n3.r*.12f,0,n1.g*.10f+n3.g*.12f); sn.ao=1; sn.r=.55f+.2f*fine; float dirty=smoothstep(edge+4.5f,edge+.3f,rd+fine)*.55f; sn.a=mix(sn.a,float3(.36,.35,.34),dirty*saturate(.6f+sp)); m=mixm(m,sn,smoothstep(.25f,.6f,snow+.35f*sp)); }
        float shore=smoothstep(2.6f,.7f,w.y+med*.8f)*smoothstep(.40f,.2f,slope), wetS=smoothstep(.8f,.15f,w.y); m.a=mix(m.a,mix(float3(.26,.25,.23),float3(.09,.09,.08),wetS)*(.85f+.35f*fine),shore); m.r=mix(m.r,mix(.9f,.3f,wetS),shore);
    }
    else {                                                                                                                                        // the city: paving near the street, asphalt behind
        Mat pa=grey(photo(1,w.xz,dx,dy,.40f,dist,lb,0),.5f,float3(.62,.62,.64)); Mat as=grey(photo(2,w.xz,dx,dy,.20f,dist,lb,0),.6f,float3(.34,.34,.36)); m=mixm(pa,as,smoothstep(16.f,18.f,rd)); m.a*=.85f+.25f*med; float wt=saturate(FRAME.look.x*(.45f+.7f*(n1.r*.6f+.5f))), pd=smoothstep(.62f,.86f,wt+fine*.14f); m.a*=1-.45f*wt; m.r=mix(m.r,mix(.30f,.05f,pd),wt); m.dn*=1-mix(.45f,.96f,pd)*wt; if(dist<30&&pd>0){ float2 q=rings(w.xz,FRAME.eye.w)*pd*smoothstep(30.f,12.f,dist); m.dn+=float3(q.x,0,q.y)*.20f; } }
    m.dn*=1.15f; m.ao*=saturate(.72f+.36f*inf.a); return m;
}
#endif

// ================= the land: rings of grid around the camera, finer near, coarser far
struct GridU { float2 centre; float step; float lod; };
#ifdef E_terrain_vs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { GridU u_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C2_ { int N_; };
TO terrain_vs(uint id){ const GridU u=C1_(SB(1)).u_; const int N=C2_(SB(2)).N_;
    float s=u.step, edge=FRAME.roadc.x+VERGE; float2 q=u.centre+(float2(id%(N+1),id/(N+1))-N/2)*s; float rd=textureLod(sampler2D(TEX(1),smpC),mapUV(q),u.lod).r*RD_MAX, y=landH(TEX(0),q,u.lod);
    if(s<1.5f) y+=detail(q.x,q.y,rd,edge); else y-=(1-smoothstep(edge+1+s,edge+4+s*3,rd))*s*.16f; y-=.03f*(s-.5f); float3 w=float3(q.x,y,q.y); return TO(mul(FRAME.viewProj,float4(w,1)),w);
}
layout(location=0) out float3 o_w;
void main(){ TO o=terrain_vs(uint(gl_VertexIndex)); gl_Position=o.pos; o_w=o.w; }
#endif
GB groundOut(float3 w,float3 N,Mat m,float2 vel){ N=normalize(N+m.dn); return GB(float4(sqrt(saturate(m.a)),saturate(m.ao)),float4(N,clamp(m.r,.06f,1.f)),(float4(0)),vel); }
#ifdef E_terrain_fs
GB terrain_fs(TO v){
    float2 uv=mapUV(v.w.xz); float3 N=landN(TEX(8),uv); return groundOut(v.w,N,groundMat(v.w,N,texture(sampler2D(TEX(9),smpT),uv),distance(v.w,FRAME.eye.xyz),TEX(10),TEX(11)),motion(v.w,v.w));
}
layout(location=0) in float3 i_w; layout(location=0) out float4 c0; layout(location=1) out float4 c1; layout(location=2) out float4 c2; layout(location=3) out float2 c3;
void main(){ TO v; v.pos=gl_FragCoord; v.w=i_w; GB r=terrain_fs(v); c0=r.albedo; c1=r.normal; c2=r.mat; c3=r.vel; }
#endif

// ================= the road: its own strip of mesh; uv = metres round the lap, metres right of the centre
struct RO { float4 pos; float3 w; float3 n; float3 t; float2 uv; float4 col; };
#ifdef E_road_vs
RO road_vs(uint id){   VtxU v=vtx(VtxR(SB(2)).v[id]); float3 w=v.p; return RO(mul(FRAME.viewProj,float4(w,1)),w,(float3(v.n)),float3(float(v.jn.x)/127.5f-1,0,float(v.jn.y)/127.5f-1),v.uv,(float4(v.col))/255); }
layout(location=0) out float3 o_w; layout(location=1) out float3 o_n; layout(location=2) out float3 o_t; layout(location=3) out float2 o_uv; layout(location=4) out float4 o_col;
void main(){ RO o=road_vs(uint(gl_VertexIndex)); gl_Position=o.pos; o_w=o.w; o_n=o.n; o_t=o.t; o_uv=o.uv; o_col=o.col; }
#endif
#ifdef E_road_fs
GB road_fs(RO v){
    float3 w=v.w, N=normalize(v.n), tn=normalize(v.t), rt=normalize(cross(N,tn)); float s=v.uv.x, d=v.uv.y, a=fabs(d), H=FRAME.roadc.x, dist=distance(w,FRAME.eye.xyz), lb=FRAME.roadc.w; int biome=int(FRAME.roadc.z); float2 dx=dfdx(w.xz),dy=dfdy(w.xz); float coat=0; const float2 gx=dfdx(v.uv),gy=dfdy(v.uv); const float aa=max(fwidth(d),.004f); const float2 muv=mapUV(w.xz),mdx=dx*FRAME.map.z,mdy=dy*FRAME.map.z;
    float3 e1=texture(sampler2D(TEX(10),smpR),w.xz/2.3f).rgb*2-1, e2=texture(sampler2D(TEX(10),smpR),w.xz/23).rgb*2-1, e3=texture(sampler2D(TEX(10),smpR),float2(s/31,d/19)).rgb*2-1;
    float edge=biome==CITY?H+.60f:H+e2.g*.30f+e1.r*.20f-.12f, tar=smoothstep(edge+.05f+dist*.0006f,edge-.05f-dist*.0006f,a); Mat m;
    if(tar<.999f){ float4 inf=textureGrad(sampler2D(TEX(9),smpT),muv,mdx,mdy); inf.r=min(inf.r,a/RD_MAX); inf.g=.5f; inf.b=.5f; m=groundMat(w,N,inf,dist,TEX(10),TEX(11)); if(biome==CITY&&a<H+.92f){ float j=smoothstep(.012f,.02f,fabs(fract(s*.8f)-.5f)*1.25f); m.a=float3(.155,.150,.142)*(.75f+.4f*e1.g)*mix(.4f,1.f,j); m.r=.42f; m.dn*=.4f; } }
    if(tar>.001f){
        Mat r=photo(0,w.xz,dx,dy,.46f,dist*.40f,lb,0); float grain=lum(r.a)/max(lum(textureLod(sampler2D(TEX(0),smpR),w.xz*.46f,6).rgb),.01f); grain=mix(grain,1.f,smoothstep(26.f,70.f,dist));
        float run=textureGrad(sampler2D(TEX(10),smpR),float2(s/97,d/2.1f),float2(gx.x/97,gx.y/2.1f),float2(gy.x/97,gy.y/2.1f)).g*2-1, run2=textureGrad(sampler2D(TEX(10),smpR),float2(s/37,d/.62f),float2(gx.x/37,gx.y/.62f),float2(gy.x/37,gy.y/.62f)).b*2-1; r.a=float3(.118,.115,.112)*mix(1.f,grain,.85f)*(1+.30f*run+.17f*run2+.12f*e2.r); r.r=.86f-.10f*run2; r.ao*=.85f;
        float lane=fabs(a-H*.34f), worn=smoothstep(.36f,.0f,fabs(lane-.72f)); r.a*=1-.20f*worn; r.r-=.12f*worn;                                        // wheel tracks polished by traffic
        r.a*=1-.26f*smoothstep(.45f,.0f,lane)*saturate(.55f+e3.b);                                                                                  // oil down the middle of each lane
        float mend=smoothstep(.30f,.33f,textureGrad(sampler2D(TEX(10),smpR),float2(s/190,floor(d/(H*.67f)+.5f)*.37f+.2f),float2(gx.x/190,0),float2(gy.x/190,0)).r*2-1); r.a*=1-.30f*mend; r.r-=.05f*mend;     // repairs
        float sn=d+(textureGrad(sampler2D(TEX(10),smpR),float2(s/23,.31f+floor(s/171)*.17f),float2(gx.x/23,0),float2(gy.x/23,0)).g-.5f)*3.4f-(h01(int(floor(s/171)),7)-.5f)*H*1.5f, seal=smoothstep(.040f+dist*.0009f,.022f,fabs(sn))*step(.42f,h01(int(floor(s/171)),3))*smoothstep(0.f,6.f,fmod(s,171.f))*smoothstep(171.f,165.f,fmod(s,171.f)); r.a=mix(r.a,(float3(.017)),seal*.9f); r.r=mix(r.r,.38f,seal); r.dn*=1-.7f*seal;   // cracks somebody sealed with tar
        float2 cp=w.xz/9.7f+e1.rg*.035f; float cr=fabs(textureGrad(sampler2D(TEX(10),smpR),cp*float2(1,.6f),dx/9.7f*float2(1,.6f),dy/9.7f*float2(1,.6f)).g-.5f), crack=smoothstep(.012f,.003f,cr)*smoothstep(.05f,.45f,e2.b)*(1-mend)*smoothstep(55.f,18.f,dist); r.a*=1-.75f*crack; r.r=mix(r.r,.45f,crack*.6f);
        float rub=v.col.r*smoothstep(1.5f,.2f,fabs(d-(v.col.g*2-1)*H))*saturate(.65f+.7f*textureGrad(sampler2D(TEX(10),smpR),float2(s/140,d/1.3f),float2(gx.x/140,gx.y/1.3f),float2(gy.x/140,gy.y/1.3f)).b); r.a*=1-.45f*rub; r.r-=.12f*rub;   // rubber laid down where everybody brakes
        float wear=saturate(.86f+.55f*e1.b+.30f*e2.r), yel=0, whi=smoothstep(.065f+aa,.065f-aa,fabs(a-(H-.38f)));
        float dash=smoothstep(.0f,.12f,fract(s/12))*smoothstep(.37f,.25f,fract(s/12)); bool twin=v.col.b>.5f;                                            // solid double line in bends, broken line on straights
        if(biome==ALPINE||biome==CITY) whi=max(whi,smoothstep(.06f+aa,.06f-aa,a)*(twin?1.f:dash)); else yel=twin?smoothstep(.055f+aa,.055f-aa,fabs(a-.13f)):smoothstep(.065f+aa,.065f-aa,a)*dash;
        float paint=max(yel,whi)*wear; r.a=mix(r.a,yel>whi?float3(.66,.36,.035):float3(.66,.645,.60),paint*.93f); r.r=mix(r.r,.50f,paint); r.dn*=1-.4f*paint;
        float sl=s<FRAME.roadc.y*.5f?s:s-FRAME.roadc.y; if(fabs(sl)<1.6f&&a<H-.4f){ float2 q=floor(float2(sl+1.6f,d+H)/.4f); float ck=fmod(q.x+q.y,2.f); r.a=mix(r.a,ck>.5f?(float3(.70)):(float3(.018)),smoothstep(1.6f,1.57f,fabs(sl))*saturate(wear+.2f)); r.r=.5f; }
        float dirt=smoothstep(H-1.1f,H+.1f,a+e2.r*.8f+e1.g*.25f); r.a=mix(r.a,r.a*.5f+(biome==DESERT?float3(.27,.140,.066):biome==ALPINE?float3(.075,.070,.060):biome==CITY?float3(.045,.044,.043):float3(.105,.078,.050)),dirt*(biome==DESERT?.88f:.7f)); r.r=mix(r.r,.95f,dirt);
        float turn=v.col.a, md=d-(v.col.g*2-1)*H, skid=turn*max(smoothstep(.16f,.05f,fabs(md+.35f+.5f*(textureGrad(sampler2D(TEX(10),smpR),float2(s/61,.2f),float2(gx.x/61,0),float2(gy.x/61,0)).r-.5f)))*step(.45f,textureGrad(sampler2D(TEX(10),smpR),float2(s/47,.73f),float2(gx.x/47,0),float2(gy.x/47,0)).g),smoothstep(.12f,.04f,fabs(md-.9f+.9f*(textureGrad(sampler2D(TEX(10),smpR),float2(s/83,.6f),float2(gx.x/83,0),float2(gy.x/83,0)).g-.5f)))*step(.52f,textureGrad(sampler2D(TEX(10),smpR),float2(s/39,.13f),float2(gx.x/39,0),float2(gy.x/39,0)).b)); r.a*=1-.55f*skid; r.r-=.10f*skid;
        float wet=FRAME.look.x*(1-dirt*.6f); if(biome==CITY){ float low=saturate(.46f+e2.g*.80f+e3.r*.60f+.40f*worn-.20f*mend), pud=smoothstep(.44f,.74f,low+.10f*(1-grain)), g=grain-1; r.a*=.46f; r.r=mix(clamp(.27f-g*.32f,.13f,.46f),.035f,pud); r.dn*=mix(.55f,.04f,pud); r.ao=1; if(dist<38&&(s<FRAME.roof.x||s>FRAME.roof.y)){ float2 q=rings(w.xz,FRAME.eye.w)*pud*smoothstep(38.f,14.f,dist); r.dn+=float3(q.x,0,q.y)*.22f; } }
        else if(wet>0){ float low=saturate(.5f+e2.g*.75f+e3.r*.55f+.35f*worn-.15f*mend), damp=saturate(wet*(.55f+.9f*low)), pud=smoothstep(.74f,.98f,wet*.55f+low*.55f); float g=(grain-1)*.55f; r.a*=1-.42f*damp; r.r=mix(r.r,mix(clamp(.40f-g*.35f,.22f,.62f),.05f,pud),damp); r.dn*=1-.88f*pud-.25f*damp*(1-pud); r.ao=mix(r.ao,1.f,.6f*damp); }
        { float in_=smoothstep(FRAME.roof.x-1.5f,FRAME.roof.x+7,s)*smoothstep(FRAME.roof.y+1.5f,FRAME.roof.y-7,s); r.ao*=mix(1.f,FRAME.roof.z,in_); }
        r.r=clamp(r.r,.035f,1.f); if(tar>.999f) m=r; else m=mixm(m,r,tar); }
    N=normalize(N+(tar>.5f?.8f:1.f)*m.dn*smoothstep(420.f,60.f,dist)); return GB(float4(sqrt(saturate(m.a)),m.ao),float4(N,clamp(m.r,.035f,1.f)),float4(0,coat,0,0),motion(w,w));
}
layout(location=0) in float3 i_w; layout(location=1) in float3 i_n; layout(location=2) in float3 i_t; layout(location=3) in float2 i_uv; layout(location=4) in float4 i_col; layout(location=0) out float4 c0; layout(location=1) out float4 c1; layout(location=2) out float4 c2; layout(location=3) out float2 c3;
void main(){ RO v; v.pos=gl_FragCoord; v.w=i_w; v.n=i_n; v.t=i_t; v.uv=i_uv; v.col=i_col; GB r=road_fs(v); c0=r.albedo; c1=r.normal; c2=r.mat; c3=r.vel; }
#endif

// ================= sea
#ifdef E_water_vs
TO water_vs(uint id){   float2 q=float2((0x32>>id)&1,(0x2C>>id)&1)*2-1; float3 w=float3(FRAME.eye.x+q.x*14000,0,FRAME.eye.z+q.y*14000); return TO(mul(FRAME.viewProj,float4(w,1)),w); }
layout(location=0) out float3 o_w;
void main(){ TO o=water_vs(uint(gl_VertexIndex)); gl_Position=o.pos; o_w=o.w; }
#endif
float2 waveAt(texture2D Wv,float2 p,float t,float an,float size,float2 drift){ const float2 k=float2(cos(an),sin(an)), q=float2(p.x*k.x-p.y*k.y,p.x*k.y+p.y*k.x), s=texture(sampler2D(Wv,smpR),q/size+drift*t).xy; return float2(s.x*k.x+s.y*k.y,s.y*k.x-s.x*k.y); }
#ifdef E_water_fs
GB water_fs(TO v){
    float3 w=v.w; float dist=distance(w,FRAME.eye.xyz), t=FRAME.eye.w, calm=FRAME.roadc.z==COAST?1.f:.45f; float2 p=w.xz;
    // four sizes of waves, each turned by its own odd angle so that the repeats never line up, in patches of rougher and calmer water
        const float far=smoothstep(120.f,1500.f,dist), gust=mix(.55f,1.40f,smoothstep(.36f,.64f,texture(sampler2D(TEX(2),smpR),p/690+t*.0007f).r*.6f+texture(sampler2D(TEX(2),smpR),float2(p.y,p.x)/210-t*.0011f).g*.4f));
    float2 g=waveAt(TEX(1),p,t,.31f,83,float2(.010f,.006f))*.80f+waveAt(TEX(1),p,t,1.23f,37,float2(-.015f,.019f))*.70f+waveAt(TEX(1),p,t,-.69f,11.3f,float2(.041f,-.036f))*.50f+waveAt(TEX(1),p,t,2.17f,219,float2(.004f,-.003f))*.70f*far; g*=calm*gust*mix(1.f,.62f,far);
    { const float2 to=normalize(FRAME.eye.xz-p); g-=to*.15f*far; }                 // far away we see mostly the sides of the waves that face us: they mirror a higher, darker part of the sky
    float3 N=normalize(float3(-g.x,1,-g.y));
    float deep=max(0.f,-landH(TEX(0),p,0)), n=texture(sampler2D(TEX(2),smpR),p/5.3f+t*.011f).r, n2=texture(sampler2D(TEX(2),smpR),p/1.7f-t*.02f).g, sw=.5f+.5f*sin(t*.7f+p.y*.03f+texture(sampler2D(TEX(2),smpR),p/90).r*14);
    float foam=smoothstep(1.7f+sw*1.3f,.15f,deep+(n-.5f)*2.2f)*smoothstep(.36f,.62f,n2*.6f+n*.45f)*smoothstep(9.f,2.f,deep)*calm; foam=max(foam,smoothstep(.40f,.62f,length(g)*.9f+n*.35f-.18f)*.35f*(calm>.9f?1:0));
    float3 c=mix(float3(.024,.085,.090),float3(.0045,.020,.032),saturate(deep/7)); c=mix(c,float3(.72,.74,.74),foam*.8f);
    return GB(float4(sqrt(c),1),float4(N,mix(clamp(.060f+dist*.00016f,.060f,.36f),.8f,foam)),float4(0,0,0,.5f),motion(w,w));
}
layout(location=0) in float3 i_w; layout(location=0) out float4 c0; layout(location=1) out float4 c1; layout(location=2) out float4 c2; layout(location=3) out float2 c3;
void main(){ TO v; v.pos=gl_FragCoord; v.w=i_w; GB r=water_fs(v); c0=r.albedo; c1=r.normal; c2=r.mat; c3=r.vel; }
#endif

// ================= grass, planted by the GPU every frame, only where the camera looks
struct GrassU { float2 centre; float cell; int side; float hgt, wid; float inner, outer; };
struct Blade { float3 p; float H; float wid, r0, r1, tone; };
READS(BladeR,Blade); WRITES(BladeW,Blade);
#ifdef E_grass_place
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { GrassU u_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C4_ { uint cap_; };
void grass_place(uint3 tid_){ const GrassU u=C1_(SB(1)).u_; const uint cap=C4_(SB(4)).cap_; uint2 g=tid_.xy;
    int2 c=(int2(floor(u.centre/u.cell)))+(int2(g))-u.side/2; float r0=h01(c.x,c.y), r1=h01(c.x+7919,c.y); float2 p=((float2(c))+float2(r0,r1))*u.cell; float dc=distance(p,FRAME.eye.xz); if(dc<u.inner||dc>u.outer) return;
    float2 uv=mapUV(p); float y=landH(TEX(0),p,0); if(y<2.8f) return; float4 q=mul(FRAME.viewProjNJ,float4(p.x,y+.2f,p.y,1)); if(dc>3&&(q.w<.2f||fabs(q.x)>q.w*1.06f+1||fabs(q.y)>q.w*1.06f+2)) return;
    float edge=FRAME.roadc.x+VERGE; float4 inf=textureLod(sampler2D(TEX(2),smpC),uv,0); float d=inf.r*RD_MAX, r2=h01(c.x,c.y+104729), r3=h01(c.x+31,c.y+977); float3 n1=textureLod(sampler2D(TEX(3),smpR),p/53,0).rgb, n3=textureLod(sampler2D(TEX(3),smpR),p/6.1f,0).rgb; if(d<edge-.35f+r2*.9f+n3.g*1.1f) return;
    float ny=landN0(TEX(1),uv).y, sl=1-ny; if(sl>.33f) return; float tuft=smoothstep(.36f,.62f,n3.r*.62f+n1.r*.42f), dens=(tuft*.92f+.08f)*smoothstep(edge-.4f,edge+2.4f,d)*smoothstep(.33f,.16f,sl); if(FRAME.roadc.z==DESERT) dens*=.10f; if(FRAME.roadc.z==ALPINE) dens*=smoothstep(150.f,112.f,y+(n1.g*2-1)*22)*(1-.6f*coverAt(p,y,sl,inf,TEX(3)).tree); if(r3>dens) return;
    Cover cv=coverAt(p,y,sl,inf,TEX(3)); if(h01(c.x+77,c.y+13)<cv.shrub*.72f+cv.rock*.95f) return; float macro=textureLod(sampler2D(TEX(3),smpR),p.yx/411,0).r*2-1, green=saturate(.62f-cv.dry*.60f-(inf.g*2-1)*.35f+macro*.4f+(n1.g*2-1)*.35f)*smoothstep(edge-1,edge+9,d);
    float ht=u.hgt*(.45f+.65f*r2)*(.45f+.95f*n1.r)*(.6f+.5f*tuft)*smoothstep(u.outer,u.outer*.72f,dc)*smoothstep(edge-.6f,edge+1.8f,d); y+=detail(p.x,p.y,d,edge); uint k; k=atomicAdd(WordW(SB(3)).v[1],1);
    if(k<cap){ Blade q_; q_.p=float3(p.x,y,p.y); q_.H=ht; q_.wid=max(u.wid,dc*.00105f*(1.35f-.5f*r2)); q_.r0=r0; q_.r1=r1; q_.tone=green; BladeW(SB(2)).v[0+k]=q_; }
}
layout(local_size_x=8,local_size_y=8) in;
void main(){ grass_place(gl_GlobalInvocationID); }
#endif
#ifdef E_grass_args
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { uint cap_; };
void grass_args(uint3 tid_){ const uint cap=C1_(SB(1)).cap_; uint i=tid_.x;  WordW a=WordW(SB(0)); const uint n=a.v[i*4+1]; a.v[i*4]=i==0?7:i==1?5:3; a.v[i*4+1]=min(n,cap); a.v[i*4+2]=0; a.v[i*4+3]=0; }
layout(local_size_x=1,local_size_y=1) in;
void main(){ grass_args(gl_GlobalInvocationID); }
#endif
struct GO { float4 pos; float3 w; float3 n; float3 c; float k; };
#ifdef E_grass_vs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C2_ { uint corners_; };
GO grass_vs(uint id,uint in_){ const uint corners=C2_(SB(2)).corners_;
    Blade b=BladeR(SB(1)).v[in_+0]; float3 g=b.p; float r2=fract(b.r0*17.3f+b.r1*5.1f), r3=fract(b.r0*9.7f+b.r1*31.7f), k=float(id/2)/float(corners/2), side=(id&1)!=0?1:-1; if(id==corners-1){ k=1; side=0; }
    float an=b.r1*6.283f; float3 rt=float3(cos(an),0,sin(an)), fw=float3(-rt.z,0,rt.x); float t=FRAME.eye.w, gust=textureLod(sampler2D(TEX(0),smpR),g.xz/64+float2(.021f,.012f)*t,1).r, sway=(gust-.40f)*.75f+sin(t*4.6f+b.r0*30)*.045f, bend=.15f+.55f*r3;
    float3 P=g+rt*side*b.wid*(1-k*.80f)+fw*bend*b.H*k*k+float3(.8,0,.35)*sway*b.H*k*k; P.y+=b.H*k*(1-.25f*bend*k);
    bool alp=FRAME.roadc.z==ALPINE; float3 dry=mix(float3(.46,.305,.110),float3(.33,.225,.080),r2), grn=mix(float3(.120,.145,.036),float3(.185,.180,.048),r2); if(alp){ dry=mix(float3(.24,.225,.085),float3(.17,.19,.06),r2); grn=mix(float3(.085,.140,.036),float3(.125,.165,.045),r2); } float3 c=mix(dry,grn,b.tone*.85f); float seed=step(.55f,r3)*(corners==7?1.f:0.f)*(1-b.tone); if(seed>0) { side*=mix(.45f,1.9f,smoothstep(.45f,.80f,k)); c=mix(c,float3(.50,.36,.17),smoothstep(.55f,.8f,k)); } float far=smoothstep(25.f,120.f,distance(b.p,FRAME.eye.xyz));
    return GO(mul(FRAME.viewProj,float4(P,1)),P,normalize(float3(0,1,0)*.85f+fw*-.32f+rt*side*.42f),c*mix(.30f+.86f*k,.86f,far)*(1+.30f*(r3-.5f)*(1-.6f*far)),mix(k,.9f,far));
}
layout(location=0) out float3 o_w; layout(location=1) out float3 o_n; layout(location=2) out float3 o_c; layout(location=3) out float o_k;
void main(){ GO o=grass_vs(uint(gl_VertexIndex),uint(gl_InstanceIndex)); gl_Position=o.pos; o_w=o.w; o_n=o.n; o_c=o.c; o_k=o.k; }
#endif
#ifdef E_grass_fs
GB grass_fs(GO v){   return GB(float4(sqrt(v.c),mix(.30f,1.f,v.k)),float4(normalize(v.n),.55f),float4(0,0,.75f,0),motion(v.w,v.w)); }
layout(location=0) in float3 i_w; layout(location=1) in float3 i_n; layout(location=2) in float3 i_c; layout(location=3) in float i_k; layout(location=0) out float4 c0; layout(location=1) out float4 c1; layout(location=2) out float4 c2; layout(location=3) out float2 c3;
void main(){ GO v; v.pos=gl_FragCoord; v.w=i_w; v.n=i_n; v.c=i_c; v.k=i_k; GB r=grass_fs(v); c0=r.albedo; c1=r.normal; c2=r.mat; c3=r.vel; }
#endif

// ================= sky
#ifdef E_sky_fs
GB sky_fs(FS v){   float2 nd=float2(v.uv.x*2-1,1-v.uv.y*2); float4 h=mul(FRAME.invViewProj,float4(nd,1e-5,1)); float3 d=normalize(h.xyz/h.w-FRAME.eye.xyz); float3 a=FRAME.eye.xyz+d*1e5, b=FRAME.prevEye.xyz+d*1e5; return GB((float4(0)),float4(0,1,0,1),float4(0,0,0,1),motion(a,b)); }
layout(location=0) in float2 i_uv; layout(location=0) out float4 c0; layout(location=1) out float4 c1; layout(location=2) out float4 c2; layout(location=3) out float2 c3;
void main(){ FS v; v.pos=gl_FragCoord; v.uv=i_uv; GB r=sky_fs(v); c0=r.albedo; c1=r.normal; c2=r.mat; c3=r.vel; }
#endif

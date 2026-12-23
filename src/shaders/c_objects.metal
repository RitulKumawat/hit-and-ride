// ================= bikes, riders, roadside things
struct Xf { float3 p,q,n; };
static Xf posed(Vtx v,constant Obj&o,constant float4x4*J,constant float4x4*K){
    float3 p=float3(v.p), n=float3(v.n), q=p;
    if(o.skinned){ float4 w=float4(v.wt)/255, a=0,b=0; float3 c=0; for(int i=0;i<4;i++) if(w[i]>0){ a+=J[v.jn[i]]*float4(p,1)*w[i]; b+=K[v.jn[i]]*float4(p,1)*w[i]; c+=(J[v.jn[i]]*float4(n,0)).xyz*w[i]; } p=a.xyz/max(a.w,.001f); q=b.xyz/max(b.w,.001f); n=c; }
    return {(o.model*float4(p,1)).xyz,(o.prev*float4(q,1)).xyz,normalize((o.model*float4(n,0)).xyz)};
}
static float4 vcol(Vtx v,constant Obj&o){ float4 c=float4(v.col)/255; c.rgb*=c.rgb; if(v.mr.w==200) c.rgb=o.tint.rgb; else if(o.kind==0||o.kind==2) c.rgb*=o.kind==2?o.tint.rgb:float3(1); return c; }
vertex VO mesh_vs(uint id [[vertex_id]], constant Frame&f [[buffer(0)]], constant Obj&ob [[buffer(1)]], const device Vtx*V [[buffer(2)]], constant float4x4*J [[buffer(3)]], constant float4x4*K [[buffer(4)]]) {
    Vtx v=V[id]; Xf x=posed(v,ob,J,K);
    return {f.viewProj*float4(x.p,1),x.p,x.q,x.n,float3(v.p),v.uv,vcol(v,ob),float4(v.mr)/255};
}
vertex ShO mesh_sh(uint id [[vertex_id]], constant float4x4&m [[buffer(0)]], constant Obj&ob [[buffer(1)]], const device Vtx*V [[buffer(2)]], constant float4x4*J [[buffer(3)]]) { Vtx v=V[id]; Xf x=posed(v,ob,J,J); return {m*float4(x.p,1),v.uv}; }
static float3 turn(float3 p,Inst i){ float c=cos(i.rot.x),s=sin(i.rot.x); return float3(p.x*c+p.z*s,p.y,-p.x*s+p.z*c); }
static float3 placed(Vtx v,Inst i,constant Obj&ob,float t){ float3 p=turn(float3(v.p)*i.posScale.w,i)+i.posScale.xyz; if(ob.kind==2){ float h=max(0.f,float(v.p.y))*i.posScale.w; p.xz+=float2(.8,.35)*(sin(t*2.1f+i.posScale.x+p.y*1.4f)*.016f+sin(t*5.3f+p.x*3+p.z*2)*.004f)*h; } return p; }
vertex VO inst_vs(uint id [[vertex_id]], uint in [[instance_id]], constant Frame&f [[buffer(0)]], constant Obj&ob [[buffer(1)]], const device Vtx*V [[buffer(2)]], const device Inst*I [[buffer(3)]]) {
    Vtx v=V[id]; Inst i=I[in]; float3 p=placed(v,i,ob,f.eye.w); float4 c=vcol(v,ob); c.rgb*=(.72f+.56f*i.rot.w)*(ob.kind==0?ob.tint.rgb:float3(1)); return {f.viewProj*float4(p,1),p,p,normalize(turn(float3(v.n),i)),float3(v.p),v.uv,c,float4(v.mr)/255};
}
vertex ShO inst_sh(uint id [[vertex_id]], uint in [[instance_id]], constant float4x4&m [[buffer(0)]], constant Obj&ob [[buffer(1)]], const device Vtx*V [[buffer(2)]], const device Inst*I [[buffer(3)]], constant float&t [[buffer(4)]]) { Vtx v=V[id]; return {m*float4(placed(v,I[in],ob,t),1),v.uv}; }
fragment void sh_fs(ShO v [[stage_in]], texture2d<float> B [[texture(0)]]) { if(B.sample(smpR,v.uv,bias(-1.f)).a<.35f) discard_fragment(); }

static float3 tipped(float3 N,float3 w,float2 uv,float3 n){ float3 dp1=dfdx(w),dp2=dfdy(w); float2 d1=dfdx(uv),d2=dfdy(uv); float3 q2=cross(dp2,N),q1=cross(N,dp1), T=q2*d1.x+q1*d2.x, Bt=q2*d1.y+q1*d2.y; float im=rsqrt(max(max(dot(T,T),dot(Bt,Bt)),1e-20f)); return normalize(T*im*n.x+Bt*im*n.y+N*n.z); }
static float edgeAt(float x,float w,float s){ return smoothstep(w+s,w-s,fabs(x)); }
// one-piece racing suit, painted and stitched by position on the body (centimetres, arms out sideways)
// boots, cuffs, plates and hump: they are parts of their own (kind 20 and up)
static void gear(float3 p,int kind,constant Obj&ob,float3 mark,float num,thread float3&c,thread float3&N,thread float&rough,thread float&coat) {
    float ax=fabs(p.x), aa=max(fwidth(p.x)+fwidth(p.y)+fwidth(p.z),.05f), h=0; float3 blk=float3(.016), A=ob.tint.rgb, B=ob.tint2.rgb; auto bump=[&](float x,float w){ h+=smoothstep(w+aa*.5f,0.f,fabs(x)); };
    if(kind==20){ c=blk*1.15f; rough=.40f; coat=.10f; float cz=mix(-3.3f,-4.4f,saturate((p.y-9)/14)); bump(p.y-14.5f,.35f); bump(p.y-30.5f,.35f); if(p.z<cz-1) bump(ax-14.3f,.3f); if(p.y>8.5f&&p.y<13.5f&&p.z>1) h+=.8f*smoothstep(.30f,.05f,fabs(fract(p.y/1.25f)-.5f))*smoothstep(.5f,.1f,aa);
        if(p.y>33.0f){ c=B; rough=.5f; } if(p.z>7&&p.y<5.6f&&p.y>.9f&&fabs(ax-17)>3.4f){ c=blk*5; rough=.32f; coat=.3f; } if(p.y>1.0f&&p.y<1.7f){ c=A; } if(p.y<=1.0f){ c=float3(.028); rough=.88f; coat=0; h+=.7f*step(.55f,fract(p.z/1.5f))*smoothstep(.6f,.15f,aa); } }
    else if(kind==21){ c=blk*1.2f; rough=.5f; coat=0; float e=ax-58; if(e>1.0f&&e<4.6f) c=A; if(e>4.6f&&e<5.4f) c=B; bump(e-1.0f,.25f); bump(e-5.4f,.25f); bump(e-9.5f,.3f); }
    else if(kind==23){ bool rim=ax>6.3f||p.y>149.5f||p.y<118; c=rim?A:blk*1.6f; rough=.33f; coat=.25f; bump(max(ax-6.3f,max(p.y-149.5f,118-p.y)),.35f); c=mix(c,mark,num); }
    else { c=kind==24?A:blk*2.6f; rough=.27f; coat=.55f; if(kind==24&&ax<30){ float s=p.y>100?p.z+3:p.y>40?p.y-50.5f:p.y-24.5f, w=p.y>100?1.0f:.9f; c=mix(c,B,smoothstep(w+aa,w-aa,fabs(s))); } }
    c*=1-.72f*saturate(h); rough=mix(rough,.7f,saturate(h)); float gr=vnoise(p.x*7+p.z*5,p.y*7+p.z*3); rough+=.10f*(gr-.5f); c*=.93f+.14f*vnoise(p.x*.35f+p.z*.4f,p.y*.35f);
}
static void leathers(float3 p,int kind,texture2d<float> T,constant Obj&ob,thread float3&c,thread float3&N,thread float&rough,thread float&coat) {
    // name on the lower back, number on the hump: one row of the picture for every rider
    const float row=ob.pad-1, rows=T.get_height()/128.f; float3 mark=lum(ob.tint2.rgb)>max(.12f,lum(ob.tint.rgb))?ob.tint2.rgb:lum(ob.tint.rgb)>.05f?ob.tint.rgb:float3(.62f); float2 nu=float2((10.4f-p.x)/20.8f,(109.7f-p.y)/6.4f), hu=float2((5.9f-p.x)/11.8f,(145.5f-p.y)/16.5f); float2 cl=saturate(nu), ch=saturate(hu); float2 u0=float2(cl.x*.75f,(row+cl.y)/rows), u1=float2(.8f+ch.x*.2f,(row+ch.y)/rows);
    float name=T.sample(smpT,u0,gradient2d(dfdx(p.xy)*float2(-.75f/20.8f,-1/(6.4f*rows)),dfdy(p.xy)*float2(-.75f/20.8f,-1/(6.4f*rows)))).r*float(p.z<-2&&row>=0&&all(nu==cl)), num=T.sample(smpT,u1,gradient2d(dfdx(p.xy)*float2(-.2f/11.8f,-1/(16.5f*rows)),dfdy(p.xy)*float2(-.2f/11.8f,-1/(16.5f*rows)))).r*float(row>=0&&all(hu==ch));
    if(kind>=20){ gear(p,kind,ob,mark,num,c,N,rough,coat); return; }
    float ax=fabs(p.x); bool arm=ax>20&&p.y>120, glove=ax>69, boot=false; float3 blk=float3(.016), A=ob.tint.rgb, B=ob.tint2.rgb; c=blk; rough=.47f; coat=0; float aa=max(fwidth(p.x)+fwidth(p.y),.05f), h=0, soft=1;
    auto bump=[&](float x,float w){ h+=smoothstep(w,0.f,fabs(x)); };
    if(!arm&&p.y>98){ float v=p.y-128-ax*.55f; c=mix(c,B,edgeAt(v,7.6f,aa)); c=mix(c,A,edgeAt(v,6.2f,aa)); if(p.y>137+ax*.2f) c=mix(c,A,.95f); if(p.z<0&&ax<7.5f&&p.y>118){ c=blk*1.3f; rough=.38f; soft=.2f; } bump(v-7.6f,.35f); bump(ax-7.5f,p.z<0?.4f:.01f); bump(ax,p.z>0?.35f:.01f); if(p.z>0&&ax<.55f){ c=float3(.35); rough=.35f; } }
    if(arm){ float b=ax-34; c=mix(c,B,edgeAt(b,5.2f,aa)); c=mix(c,A,edgeAt(b,3.8f,aa)); bump(b-5.2f,.35f); bump(b+5.2f,.35f); float el=ax-47; if(p.z<1&&fabs(el)<6){ c=mix(c,blk*2.2f,.9f); rough=.36f; soft=.15f; bump(fabs(el)-6,.4f); } bump(ax-61,.4f); }
    if(glove){ c=blk*1.2f; rough=.55f; float k=ax-70.5f; bump(k,.5f); if(fabs(k)<1.6f) c=A; if(ax>77&&p.y>136){ c=blk*3; rough=.25f; soft=.1f; } }
    if(p.y<98&&!boot){ float sx=edgeAt(p.z+1,2.6f,aa)*step(9.f,ax)*step(56.f,p.y); c=mix(c,A,sx); bump(fabs(p.z+1)-2.6f,.3f*step(9.f,ax)); float2 kq=float2(p.y-50,(ax-9.5f)*1.3f); float kn=length(kq)-7.5f; if(p.z>1){ if(kn<0){ c=blk*1.8f; rough=.34f; soft=.15f; } bump(kn,.45f); } bump(p.y-97,.5f); if(p.y>78&&p.z<-3){ c=blk*.9f; rough=.62f; } }
    if(boot){ c=blk*.9f; rough=.30f; coat=.15f; bump(p.y-26,.6f); bump(p.y-17,.35f); if(p.y>9&&p.y<23&&p.z>2) { c=A; } if(p.y<2.2f){ c=blk*.6f; rough=.8f; coat=0; } }
    if(!arm&&p.z<0&&p.y>84&&p.y<100&&p.y>86) h+=.55f*smoothstep(.32f,.05f,fabs(fract(p.y/1.3f)-.5f))*smoothstep(.55f,.12f,aa)*step(ax,11.f);          // the stretch panel above the seat
    c=mix(c,mark,name); if(name>.5f) rough=.42f;
    // wrinkles where leather folds: finer round elbows, knees and waist
    float fold=arm?smoothstep(14.f,2.f,fabs(ax-47))+.35f:smoothstep(16.f,3.f,fabs(p.y-54))+smoothstep(14.f,2.f,fabs(p.y-101))*.9f+.30f; float e=.45f; float3 q=arm?p.yxz*float3(.20f,.42f,.20f):p*float3(.20f,.42f,.20f);
    auto W=[&](float3 z){ return vnoise(z.x+z.z*1.3f,z.y+z.z*.3f)+.42f*vnoise(z.x*2.1f-z.z*2,z.y*2.3f+5); }; float w0=W(q); float3 g=float3(W(q+float3(e,0,0))-w0,W(q+float3(0,e,0))-w0,W(q+float3(0,0,e))-w0)/e; if(arm) g=g.yxz; N=normalize(N-.115f*fold*soft*g);
    c*=1-.75f*saturate(h); rough=mix(rough,.7f,saturate(h)); float gr=vnoise(p.x*7+p.z*5,p.y*7+p.z*3); rough+=.13f*(gr-.5f); c*=.93f+.14f*vnoise(p.x*.35f+p.z*.2f,p.y*.35f);
}
// weather leaves its marks on everything that stands outside: blotches, rain streaks down walls, dirt near the ground, lines of the wooden forms on concrete
static void worn(float3 w,float3 n0,float metal,thread float3&c,thread float3&N,thread float&rough) {
    float3 a=fabs(n0); bool flat_=a.y>.7f; float2 p=flat_?w.xz:a.x>a.z?float2(w.z,w.y):float2(w.x,w.y); float px=max(fwidth(p.x)+fwidth(p.y),1e-4f), k=(1-metal*.75f)*smoothstep(.12f,.55f,rough);
    float big=vnoise(p.x*.33f+17,p.y*.21f)*.6f+vnoise(p.x*.9f+3,p.y*.7f)*.4f, mid=vnoise(p.x*3.1f+9,p.y*2.3f), run=flat_?.5f:vnoise(p.x*4.6f,p.y*.22f+7)*.65f+vnoise(p.x*13.f,p.y*.5f)*.35f, fine=mix(.5f,vnoise(p.x*61,p.y*57),smoothstep(.009f,.003f,px)); float t=.62f*(big-.5f)+.28f*(mid-.5f)+.62f*(run-.5f)*(flat_?0:1)+.20f*(fine-.5f);
    c*=1+k*t*1.15f; c=mix(c,c*float3(.80f,.70f,.56f),k*smoothstep(.60f,.86f,run)*.55f); rough=clamp(rough+k*(mid-.5f)*.22f,.05f,1.f);
    if(rough>.72f&&!flat_&&lum(c)>.14f){ float2 f=fabs(fract(float2(p.x/4.8f,p.y/1.22f))-.5f)*float2(4.8f,1.22f); float d=min(2.4f-f.x,.61f-f.y); c*=1-.34f*k*smoothstep(.022f+px,.004f,d)*smoothstep(.09f,.02f,px); }
    if(px<.02f&&rough>.5f){ float e=.012f; float3 t1=normalize(cross(n0,a.y<.9f?float3(0,1,0):float3(1,0,0))),t2=cross(n0,t1); float h0=vnoise(p.x*34,p.y*34),h1=vnoise((p.x+e)*34,p.y*34),h2=vnoise(p.x*34,(p.y+e)*34); N=normalize(N-(t1*(h1-h0)+t2*(h2-h0))*.28f*k*smoothstep(.02f,.004f,px)); }
}
fragment GB mesh_fs(VO v [[stage_in]], bool front [[front_facing]], constant Frame&f [[buffer(0)]], constant Obj&ob [[buffer(1)]], texture2d<float> B [[texture(0)]], texture2d<float> Nt [[texture(1)]], texture2d<float> M [[texture(2)]]) {
    if(LEAFY&&ob.tint2.w>0&&ign(v.pos.xy,f.jitter.z)<ob.tint2.w) discard_fragment();          // a rider who is almost inside the camera turns transparent
    float3 V=normalize(f.eye.xyz-v.w), N=normalize(v.n); if(dot(N,V)<-.15f) N=-N; float3 c=v.col.rgb; float metal=v.mr.x, rough=v.mr.y, coat=v.mr.z, ao=1, trans=0, type=0, lb=f.roadc.w;
    const bool lens=(ob.tex&8)&&v.mr.w>.99f, own=ob.kind==0&&v.mr.w>.77f&&!lens;          // painted panels and lamps do not look at the picture the rest of the bike wears
    if((ob.tex&1)&&!own){ float4 s=B.sample(smpR,v.uv,bias(ob.kind==2?lb-.7f:lb)); if(ob.kind==2){ trans=.6f; } if(LEAFY&&s.a<(ob.kind==2?.35f:.5f)) discard_fragment(); c*=s.rgb; }
    if((ob.tex&4)&&!own){ float3 m=M.sample(smpR,v.uv,bias(lb)).rgb; ao=ob.kind==3||(ob.tex&8)?1:m.r; rough=m.g; metal=m.b; }
    if((ob.tex&2)&&!own) N=tipped(N,v.w,v.uv,Nt.sample(smpR,v.uv,bias(lb)).rgb*2-1);
    if(ob.kind==1) leathers(v.b,int(v.mr.w*255+.5f),B,ob,c,N,rough,coat);
    if(ob.kind==6&&v.mr.w<.5f) worn(v.w,normalize(v.n),metal,c,N,rough);
    if(ob.kind==3){ float l=lum(c); c=mix(c,ob.tint.rgb*(.35f+l*3),smoothstep(.02f,.06f,l)*.0f); }
    if(lens){ const float red=smoothstep(1.6f,3.f,c.r/max(c.g,.01f)); const bool rear=v.mr.z<.17f; if(rear&&!(ob.tex&1)) c=float3(.45f,.012f,.010f); const float on=rear?((ob.tex&1)?red:1.f)*(.10f*ob.tint2.y+.55f*ob.tint2.x):.30f*ob.tint2.y; metal=0; rough=.05f; coat=1; ao=1; if(on>.02f){ type=1; coat=on; if(rear) c=max(c,float3(.30f,.010f,.008f))*float3(1,.25f,.25f); else c=max(c,.35f*float3(1)); } }          // the lamp of a car: glass, which only glows when it is switched on
    else if(v.mr.w>.99f&&(ob.kind==0||ob.kind==6)){ type=1; coat=v.mr.z*(ob.kind==0?1-.93f*ob.tint2.y:1); if(c.r>c.g*6){ float st=smoothstep(.25f,.5f,fabs(fract(v.b.y*70)-.5f)*2); coat*=(.35f+1.5f*ob.tint2.x)*(.45f+.55f*st); } }                          // a lamp: its brightness travels in the coat channel
    // very small shiny details would sparkle: soften them when they are smaller than a pixel
    float3 dn=fwidth(N); rough=sqrt(saturate(rough*rough+min(dot(dn,dn)*.25f,.12f)));
    if(f.art.x==1) c=ob.kind==1||ob.kind==3||ob.tint2.z>.5f?float3(1,.09f,0):float3(0);
    return {float4(sqrt(saturate(c)),ao),float4(N,clamp(rough,.045f,1.f)),float4(metal,coat,trans,type),motion(v.w,v.pw,f)};
}

// ================= smoke, dust, sparks and the glow round lamps; drawn after the lighting
struct SO { float4 pos [[position]]; float2 q; float4 col; float4 misc; float depth; };
vertex SO sprite_vs(uint id [[vertex_id]], uint in [[instance_id]], constant Frame&f [[buffer(0)]], const device Sprite*S [[buffer(1)]]) {
    Sprite s=S[in]; float2 q=float2((0x32>>id)&1,(0x2C>>id)&1)*2-1; float3 c=s.pos.xyz; float cs=cos(s.misc.x),sn=sin(s.misc.x); float2 r=float2(q.x*cs-q.y*sn,q.x*sn+q.y*cs)*s.pos.w*float2(1,1); if(s.misc.y>1.5f){ r=float2(q.x*s.misc.z,q.y); r=float2(r.x*cs-r.y*sn,r.x*sn+r.y*cs)*s.pos.w; }
    float3 w=c+f.right.xyz*r.x+f.up.xyz*r.y; if(s.misc.y>2.5f){ float3 N=s.col.xyz, d=float3(sn,0,cs), T=normalize(d-N*dot(d,N)); w=c+(T*q.y*s.misc.z+cross(N,T)*q.x)*s.pos.w+N*.008f; }          // kind 3 lies flat on the road
    return {f.viewProj*float4(w,1),q,s.col,s.misc,dot(w-f.eye.xyz,f.fwd.xyz)};
}
fragment float4 sprite_fs(SO v [[stage_in]], constant Frame&f [[buffer(0)]], depth2d<float> Z [[texture(0)]], texture2d<float> Nz [[texture(1)]]) {
    float r=length(v.q); if(r>1) discard_fragment(); float zz=Z.read(uint2(v.pos.xy)), dz=.1f/max(zz,1e-6f)-v.depth;
    if(v.misc.y>2.5f){ float k=1-r*r; return float4(0,0,0,k*sqrt(k)*v.col.a*smoothstep(-.050f,-.012f,dz)*smoothstep(.30f,.10f,dz)); }          // where a tyre presses on the road hardly any light gets in
    if(v.misc.y>.5f){ float g=v.misc.y>1.5f?smoothstep(1.f,.0f,r):pow(1-r,2.6f); return float4(v.col.rgb*g*v.col.a*(v.misc.y>1.5f?step(0.f,dz):smoothstep(-.8f,.2f,dz)),0); }
    float n=Nz.sample(smpR,v.q*.21f+v.misc.w).r*.62f+Nz.sample(smpR,v.q*.55f+v.misc.w*1.7f).g*.38f, a=smoothstep(1.f,.25f,r+(n-.5f)*1.15f)*v.col.a*saturate(dz/.7f); return float4(v.col.rgb*(.72f+.56f*n)*a,a);
}

// ================= overhead wires: ribbons that face the camera. One thinner than a pixel is drawn a pixel wide and lets the sky through
struct WireO { float4 pos [[position]]; float3 w; float side, half_, px, r, d, depth; };
struct WireP { float4 c [[color(0)]]; float2 vel [[color(1)]]; };
vertex WireO wire_vs(uint id [[vertex_id]], constant Frame&f [[buffer(0)]], const device Vtx*V [[buffer(2)]]) {
    Vtx v=V[id]; float3 p=float3(v.p), e=p-f.eye.xyz; float d=length(e), r=float(v.jn.x)*.001f, px=d*1.25f*f.inres.w, h=r+px, s=v.uv.x*2-1; p+=normalize(cross(float3(v.n),e))*(s*h);
    return {f.viewProj*float4(p,1),p,s,h,px,r,d,dot(p-f.eye.xyz,f.fwd.xyz)};
}
fragment WireP wire_fs(WireO v [[stage_in]], constant Frame&f [[buffer(0)]], depth2d<float> Z [[texture(0)]]) {
    float z=Z.read(uint2(v.pos.xy)); if(z>0&&.1f/z<v.depth) discard_fragment(); float a=saturate(v.half_*(1-fabs(v.side))/v.px)*min(1.f,3.4f*v.r/v.px)*.92f*smoothstep(420.f,120.f,v.d); if(a<.004f) discard_fragment(); return {float4(0,0,0,a),motion(v.w,v.w,f)};
}

// ================= rain: seven thousand drops in a box that travels with the camera, each a thin line, lit by the lamps around it
struct RainO { float4 pos [[position]]; float2 q; float3 c; float depth; };
struct LampCell { ushort id[12]; };
vertex RainO rain_vs(uint id [[vertex_id]], uint in [[instance_id]], constant Frame&f [[buffer(0)]], constant float4&cam [[buffer(1)]], const device Light*lamps [[buffer(2)]], const device LampCell*cells [[buffer(3)]]) {
    int k=int(in); float near_=k%3==0?.42f:1, h4=h01(k,4); float3 B=float3(30,16,30)*near_, h=float3(h01(k,1),h01(k,2),h01(k,3)), v=float3(1.5f,-8.8f,.7f)*(.82f+.36f*h4), c=f.eye.xyz+f.fwd.xyz*B.z*.40f, p=h*B+v*fmod(f.eye.w,600.f); p=c+(fract((p-c)/B)-.5f)*B; float3 rel=v-cam.xyz, dl=rel*.0105f; float d=distance(p,f.eye.xyz), w=max(.0022f,d*.00052f); float2 q=float2((0x32>>id)&1,(0x2C>>id)&1)*2-1; float3 sd=normalize(cross(dl,p-f.eye.xyz)), x=p+dl*(q.y*.5f)+sd*(q.x*w);
    float3 L=float3(.030f,.033f,.042f); int2 cl=int2((p.xz-f.map.xy)/16); if(all(cl>=0)&&all(cl<512)){ LampCell z=cells[cl.y*512+cl.x]; for(int i=0;i<12&&z.id[i]!=65535;i++){ Light l=lamps[z.id[i]]; float3 e=l.posR.xyz-p; float r2=dot(e,e),R2=l.posR.w*l.posR.w; if(r2<R2){ float a=1-r2/R2; L+=l.col.rgb*(a*a/(r2+1.5f)*.050f); } } }
    float fade=smoothstep(.35f,1.3f,d)*cam.w*min(1.f,.0045f/w*.5f+.25f)*(cl.x>=0?1.f:0.f); return {f.viewProj*float4(x,1),q,min(L,float3(3))*fade*(.5f+.7f*h4),dot(x-f.eye.xyz,f.fwd.xyz)};
}
fragment float4 rain_fs(RainO v [[stage_in]], depth2d<float> Z [[texture(0)]]) { float z=Z.read(uint2(v.pos.xy)); if(z>0&&.1f/z<v.depth) discard_fragment(); return float4(v.c*(1-v.q.x*v.q.x)*(1-v.q.y*v.q.y),0); }

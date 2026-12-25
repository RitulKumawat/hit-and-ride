// ================= bikes, riders, roadside things
struct Xf { float3 p,q,n; };
Xf posed(VtxU v,Obj o,bool past){
    float3 p=v.p, n=v.n, q=p;
    if(o.skinned!=0){ float4 w=float4(v.wt)/255, a=float4(0),b=float4(0); float3 c=float3(0); for(int i=0;i<4;i++) if(w[i]>0){ float4x4 j=BoneR(SB(3)).v[v.jn[i]]; a+=j*float4(p,1)*w[i]; c+=(j*float4(n,0)).xyz*w[i]; if(past) b+=BoneR(SB(4)).v[v.jn[i]]*float4(p,1)*w[i]; } p=a.xyz/max(a.w,.001f); q=past?b.xyz/max(b.w,.001f):p; n=c; }
    return Xf((mul(o.model,float4(p,1))).xyz,(mul(o.prev,float4(q,1))).xyz,normalize((mul(o.model,float4(n,0))).xyz));
}
float4 vcol(VtxU v,Obj o){ float4 c=(float4(v.col))/255; c.rgb*=c.rgb; if(v.mr.w==200) c.rgb=o.tint.rgb; else if(o.kind==0||o.kind==2) c.rgb*=o.kind==2?o.tint.rgb:(float3(1)); return c; }
#ifdef E_mesh_vs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { Obj ob_; };
VO mesh_vs(uint id){ const Obj ob=C1_(SB(1)).ob_;
    VtxU v=vtx(VtxR(SB(2)).v[id]); Xf x=posed(v,ob,true);
    return VO(mul(FRAME.viewProj,float4(x.p,1)),x.p,x.q,x.n,(float3(v.p)),v.uv,vcol(v,ob),(float4(v.mr))/255);
}
layout(location=0) out float3 o_w; layout(location=1) out float3 o_pw; layout(location=2) out float3 o_n; layout(location=3) out float3 o_b; layout(location=4) out float2 o_uv; layout(location=5) out float4 o_col; layout(location=6) out float4 o_mr;
void main(){ VO o=mesh_vs(uint(gl_VertexIndex)); gl_Position=o.pos; o_w=o.w; o_pw=o.pw; o_n=o.n; o_b=o.b; o_uv=o.uv; o_col=o.col; o_mr=o.mr; }
#endif
#ifdef E_mesh_sh
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C0_ { float4x4 m_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { Obj ob_; };
ShO mesh_sh(uint id){ const float4x4 m=C0_(SB(0)).m_; const Obj ob=C1_(SB(1)).ob_;  VtxU v=vtx(VtxR(SB(2)).v[id]); Xf x=posed(v,ob,false); return ShO(mul(m,float4(x.p,1)),v.uv); }
layout(location=0) out float2 o_uv;
void main(){ ShO o=mesh_sh(uint(gl_VertexIndex)); gl_Position=o.pos; o_uv=o.uv; }
#endif
float3 turn(float3 p,Inst i){ float c=cos(i.rot.x),s=sin(i.rot.x); return float3(p.x*c+p.z*s,p.y,-p.x*s+p.z*c); }
float3 placed(VtxU v,Inst i,Obj ob,float t){ float3 p=turn((float3(v.p))*i.posScale.w,i)+i.posScale.xyz; if(ob.kind==2){ float h=max(0.f,float(v.p.y))*i.posScale.w; p.xz+=float2(.8,.35)*(sin(t*2.1f+i.posScale.x+p.y*1.4f)*.016f+sin(t*5.3f+p.x*3+p.z*2)*.004f)*h; } return p; }
#ifdef E_inst_vs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { Obj ob_; };
VO inst_vs(uint id,uint in_){ const Obj ob=C1_(SB(1)).ob_;
    VtxU v=vtx(VtxR(SB(2)).v[id]); Inst i=InstR(SB(3)).v[in_+0]; float3 p=placed(v,i,ob,FRAME.eye.w); float4 c=vcol(v,ob); c.rgb*=(.72f+.56f*i.rot.w)*(ob.kind==0?ob.tint.rgb:(float3(1))); return VO(mul(FRAME.viewProj,float4(p,1)),p,p,normalize(turn((float3(v.n)),i)),(float3(v.p)),v.uv,c,(float4(v.mr))/255);
}
layout(location=0) out float3 o_w; layout(location=1) out float3 o_pw; layout(location=2) out float3 o_n; layout(location=3) out float3 o_b; layout(location=4) out float2 o_uv; layout(location=5) out float4 o_col; layout(location=6) out float4 o_mr;
void main(){ VO o=inst_vs(uint(gl_VertexIndex),uint(gl_InstanceIndex)); gl_Position=o.pos; o_w=o.w; o_pw=o.pw; o_n=o.n; o_b=o.b; o_uv=o.uv; o_col=o.col; o_mr=o.mr; }
#endif
#ifdef E_inst_sh
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C0_ { float4x4 m_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { Obj ob_; };
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C4_ { float t_; };
ShO inst_sh(uint id,uint in_){ const float4x4 m=C0_(SB(0)).m_; const Obj ob=C1_(SB(1)).ob_; const float t=C4_(SB(4)).t_;  VtxU v=vtx(VtxR(SB(2)).v[id]); return ShO(mul(m,float4(placed(v,InstR(SB(3)).v[in_+0],ob,t),1)),v.uv); }
layout(location=0) out float2 o_uv;
void main(){ ShO o=inst_sh(uint(gl_VertexIndex),uint(gl_InstanceIndex)); gl_Position=o.pos; o_uv=o.uv; }
#endif
#ifdef E_sh_fs
void sh_fs(ShO v){   if(texture(sampler2D(TEX(0),smpR),v.uv,-1.f).a<.35f) discard; }
layout(location=0) in float2 i_uv;
void main(){ ShO v; v.pos=gl_FragCoord; v.uv=i_uv; sh_fs(v); }
#endif

float3 tipped(float3 N,float3 dp1,float3 dp2,float2 d1,float2 d2,float3 n){ float3 q2=cross(dp2,N),q1=cross(N,dp1), T=q2*d1.x+q1*d2.x, Bt=q2*d1.y+q1*d2.y; float im=rsqrt(max(max(dot(T,T),dot(Bt,Bt)),1e-20f)); return normalize(T*im*n.x+Bt*im*n.y+N*n.z); }
float edgeAt(float x,float w,float s){ return smoothstep(w+s,w-s,fabs(x)); }
// one-piece racing suit, painted and stitched by position on the body (centimetres, arms out sideways)
// boots, cuffs, plates and hump: they are parts of their own (kind 20 and up)
void bumpG(inout float h,float aa,float x,float w){ h+=smoothstep(w+aa*.5f,0.f,fabs(x)); }
void gear(float3 p,float3 fw,int kind,Obj ob,float3 mark,float num,inout float3 c,inout float3 N,inout float rough,inout float coat){
    float ax=fabs(p.x), aa=max(fw.x+fw.y+fw.z,.05f), h=0; float3 blk=(float3(.016)), A=ob.tint.rgb, B=ob.tint2.rgb;
    if(kind==20){ c=blk*1.15f; rough=.40f; coat=.10f; float cz=mix(-3.3f,-4.4f,saturate((p.y-9)/14)); bumpG(h,aa,p.y-14.5f,.35f); bumpG(h,aa,p.y-30.5f,.35f); if(p.z<cz-1) bumpG(h,aa,ax-14.3f,.3f); if(p.y>8.5f&&p.y<13.5f&&p.z>1) h+=.8f*smoothstep(.30f,.05f,fabs(fract(p.y/1.25f)-.5f))*smoothstep(.5f,.1f,aa);
        if(p.y>33.0f){ c=B; rough=.5f; } if(p.z>7&&p.y<5.6f&&p.y>.9f&&fabs(ax-17)>3.4f){ c=blk*5; rough=.32f; coat=.3f; } if(p.y>1.0f&&p.y<1.7f){ c=A; } if(p.y<=1.0f){ c=(float3(.028)); rough=.88f; coat=0; h+=.7f*step(.55f,fract(p.z/1.5f))*smoothstep(.6f,.15f,aa); } }
    else if(kind==21){ c=blk*1.2f; rough=.5f; coat=0; float e=ax-58; if(e>1.0f&&e<4.6f) c=A; if(e>4.6f&&e<5.4f) c=B; bumpG(h,aa,e-1.0f,.25f); bumpG(h,aa,e-5.4f,.25f); bumpG(h,aa,e-9.5f,.3f); }
    else if(kind==23){ bool rim=ax>6.3f||p.y>149.5f||p.y<118; c=rim?A:blk*1.6f; rough=.33f; coat=.25f; bumpG(h,aa,max(ax-6.3f,max(p.y-149.5f,118-p.y)),.35f); c=mix(c,mark,num); }
    else { c=kind==24?A:blk*2.6f; rough=.27f; coat=.55f; if(kind==24&&ax<30){ float s=p.y>100?p.z+3:p.y>40?p.y-50.5f:p.y-24.5f, w=p.y>100?1.0f:.9f; c=mix(c,B,smoothstep(w+aa,w-aa,fabs(s))); } }
    c*=1-.72f*saturate(h); rough=mix(rough,.7f,saturate(h)); float gr=vnoise(p.x*7+p.z*5,p.y*7+p.z*3); rough+=.10f*(gr-.5f); c*=.93f+.14f*vnoise(p.x*.35f+p.z*.4f,p.y*.35f);
}
void bumpL(inout float h,float x,float w){ h+=smoothstep(w,0.f,fabs(x)); }
float fold2(float3 z){ return vnoise(z.x+z.z*1.3f,z.y+z.z*.3f)+.42f*vnoise(z.x*2.1f-z.z*2,z.y*2.3f+5); }
void leathers(float3 p,float3 fw,float2 px_,float2 py_,int kind,texture2D T,Obj ob,inout float3 c,inout float3 N,inout float rough,inout float coat){
    // name on the lower back, number on the hump: one row of the picture for every rider
    const float row=ob.pad-1, rows=dimT(T).y/128.f; float3 mark=lum(ob.tint2.rgb)>max(.12f,lum(ob.tint.rgb))?ob.tint2.rgb:lum(ob.tint.rgb)>.05f?ob.tint.rgb:(float3(.62f)); float2 nu=float2((10.4f-p.x)/20.8f,(109.7f-p.y)/6.4f), hu=float2((5.9f-p.x)/11.8f,(145.5f-p.y)/16.5f); float2 cl=saturate(nu), ch=saturate(hu); float2 u0=float2(cl.x*.75f,(row+cl.y)/rows), u1=float2(.8f+ch.x*.2f,(row+ch.y)/rows);
    float name=textureGrad(sampler2D(T,smpT),u0,px_*float2(-.75f/20.8f,-1/(6.4f*rows)),py_*float2(-.75f/20.8f,-1/(6.4f*rows))).r*float(p.z<-2&&row>=0&&nu==cl), num=textureGrad(sampler2D(T,smpT),u1,px_*float2(-.2f/11.8f,-1/(16.5f*rows)),py_*float2(-.2f/11.8f,-1/(16.5f*rows))).r*float(row>=0&&hu==ch);
    if(kind>=20){ gear(p,fw,kind,ob,mark,num,c,N,rough,coat); return; }
    float ax=fabs(p.x); bool arm=ax>20&&p.y>120, glove=ax>69, boot=false; float3 blk=(float3(.016)), A=ob.tint.rgb, B=ob.tint2.rgb; c=blk; rough=.47f; coat=0; float aa=max(fw.x+fw.y,.05f), h=0, soft=1;
    if(!arm&&p.y>98){ float v=p.y-128-ax*.55f; c=mix(c,B,edgeAt(v,7.6f,aa)); c=mix(c,A,edgeAt(v,6.2f,aa)); if(p.y>137+ax*.2f) c=mix(c,A,.95f); if(p.z<0&&ax<7.5f&&p.y>118){ c=blk*1.3f; rough=.38f; soft=.2f; } bumpL(h,v-7.6f,.35f); bumpL(h,ax-7.5f,p.z<0?.4f:.01f); bumpL(h,ax,p.z>0?.35f:.01f); if(p.z>0&&ax<.55f){ c=(float3(.35)); rough=.35f; } }
    if(arm){ float b=ax-34; c=mix(c,B,edgeAt(b,5.2f,aa)); c=mix(c,A,edgeAt(b,3.8f,aa)); bumpL(h,b-5.2f,.35f); bumpL(h,b+5.2f,.35f); float el=ax-47; if(p.z<1&&fabs(el)<6){ c=mix(c,blk*2.2f,.9f); rough=.36f; soft=.15f; bumpL(h,fabs(el)-6,.4f); } bumpL(h,ax-61,.4f); }
    if(glove){ c=blk*1.2f; rough=.55f; float k=ax-70.5f; bumpL(h,k,.5f); if(fabs(k)<1.6f) c=A; if(ax>77&&p.y>136){ c=blk*3; rough=.25f; soft=.1f; } }
    if(p.y<98&&!boot){ float sx=edgeAt(p.z+1,2.6f,aa)*step(9.f,ax)*step(56.f,p.y); c=mix(c,A,sx); bumpL(h,fabs(p.z+1)-2.6f,.3f*step(9.f,ax)); float2 kq=float2(p.y-50,(ax-9.5f)*1.3f); float kn=length(kq)-7.5f; if(p.z>1){ if(kn<0){ c=blk*1.8f; rough=.34f; soft=.15f; } bumpL(h,kn,.45f); } bumpL(h,p.y-97,.5f); if(p.y>78&&p.z<-3){ c=blk*.9f; rough=.62f; } }
    if(boot){ c=blk*.9f; rough=.30f; coat=.15f; bumpL(h,p.y-26,.6f); bumpL(h,p.y-17,.35f); if(p.y>9&&p.y<23&&p.z>2) { c=A; } if(p.y<2.2f){ c=blk*.6f; rough=.8f; coat=0; } }
    if(!arm&&p.z<0&&p.y>84&&p.y<100&&p.y>86) h+=.55f*smoothstep(.32f,.05f,fabs(fract(p.y/1.3f)-.5f))*smoothstep(.55f,.12f,aa)*step(ax,11.f);          // the stretch panel above the seat
    c=mix(c,mark,name); if(name>.5f) rough=.42f;
    // wrinkles where leather folds: finer round elbows, knees and waist
    float fold=arm?smoothstep(14.f,2.f,fabs(ax-47))+.35f:smoothstep(16.f,3.f,fabs(p.y-54))+smoothstep(14.f,2.f,fabs(p.y-101))*.9f+.30f; float e=.45f; float3 q=arm?p.yxz*float3(.20f,.42f,.20f):p*float3(.20f,.42f,.20f);
    float w0=fold2(q); float3 g=float3(fold2(q+float3(e,0,0))-w0,fold2(q+float3(0,e,0))-w0,fold2(q+float3(0,0,e))-w0)/e; if(arm) g=g.yxz; N=normalize(N-.115f*fold*soft*g);
    c*=1-.75f*saturate(h); rough=mix(rough,.7f,saturate(h)); float gr=vnoise(p.x*7+p.z*5,p.y*7+p.z*3); rough+=.13f*(gr-.5f); c*=.93f+.14f*vnoise(p.x*.35f+p.z*.2f,p.y*.35f);
}
// weather leaves its marks on everything that stands outside: blotches, rain streaks down walls, dirt near the ground, lines of the wooden forms on concrete
void worn(float3 w,float3 fw,float3 n0,float metal,inout float3 c,inout float3 N,inout float rough){
    float3 a=fabs(n0); bool flat_=a.y>.7f; float2 p=flat_?w.xz:a.x>a.z?float2(w.z,w.y):float2(w.x,w.y); float px=max(flat_?fw.x+fw.z:a.x>a.z?fw.z+fw.y:fw.x+fw.y,1e-4f), k=(1-metal*.75f)*smoothstep(.12f,.55f,rough);
    float big=vnoise(p.x*.33f+17,p.y*.21f)*.6f+vnoise(p.x*.9f+3,p.y*.7f)*.4f, mid=vnoise(p.x*3.1f+9,p.y*2.3f), run=flat_?.5f:vnoise(p.x*4.6f,p.y*.22f+7)*.65f+vnoise(p.x*13.f,p.y*.5f)*.35f, fine=mix(.5f,vnoise(p.x*61,p.y*57),smoothstep(.009f,.003f,px)); float t=.62f*(big-.5f)+.28f*(mid-.5f)+.62f*(run-.5f)*(flat_?0:1)+.20f*(fine-.5f);
    c*=1+k*t*1.15f; c=mix(c,c*float3(.80f,.70f,.56f),k*smoothstep(.60f,.86f,run)*.55f); rough=clamp(rough+k*(mid-.5f)*.22f,.05f,1.f);
    if(rough>.72f&&!flat_&&lum(c)>.14f){ float2 f=fabs(fract(float2(p.x/4.8f,p.y/1.22f))-.5f)*float2(4.8f,1.22f); float d=min(2.4f-f.x,.61f-f.y); c*=1-.34f*k*smoothstep(.022f+px,.004f,d)*smoothstep(.09f,.02f,px); }
    if(px<.02f&&rough>.5f){ float e=.012f; float3 t1=normalize(cross(n0,a.y<.9f?float3(0,1,0):float3(1,0,0))),t2=cross(n0,t1); float h0=vnoise(p.x*34,p.y*34),h1=vnoise((p.x+e)*34,p.y*34),h2=vnoise(p.x*34,(p.y+e)*34); N=normalize(N-(t1*(h1-h0)+t2*(h2-h0))*.28f*k*smoothstep(.02f,.004f,px)); }
}
#ifdef E_mesh_fs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { Obj ob_; };
GB mesh_fs(VO v){ const Obj ob=C1_(SB(1)).ob_;
    if(LEAFY&&ob.tint2.w>0&&ign(v.pos.xy,FRAME.jitter.z)<ob.tint2.w) discard;          // a rider who is almost inside the camera turns transparent
    float3 V=normalize(FRAME.eye.xyz-v.w), N=normalize(v.n); if(dot(N,V)<-.15f) N=-N; float3 c=v.col.rgb; float metal=v.mr.x, rough=v.mr.y, coat=v.mr.z, ao=1, trans=0, type=0, lb=FRAME.roadc.w;
    const float2 ux=dfdx(v.uv),uy=dfdy(v.uv); const float3 wx=dfdx(v.w),wy=dfdy(v.w),bw=fwidth(v.b); const float2 bx=dfdx(v.b.xy),by=dfdy(v.b.xy); const float lk=exp2(lb), lk2=exp2(lb-.7f);
    const bool lens=(ob.tex&8)!=0&&v.mr.w>.99f, own=ob.kind==0&&v.mr.w>.77f&&!lens;          // painted panels and lamps do not look at the picture the rest of the bike wears
    if((ob.tex&1)!=0&&!own){ float4 s=textureGrad(sampler2D(TEX(0),smpR),v.uv,ux*(ob.kind==2?lk2:lk),uy*(ob.kind==2?lk2:lk)); if(ob.kind==2){ trans=.6f; } if(LEAFY&&s.a<(ob.kind==2?.35f:.5f)) discard; c*=s.rgb; }
    if((ob.tex&4)!=0&&!own){ float3 m=textureGrad(sampler2D(TEX(2),smpR),v.uv,ux*lk,uy*lk).rgb; ao=ob.kind==3||(ob.tex&8)!=0?1:m.r; rough=m.g; metal=m.b; }
    if((ob.tex&2)!=0&&!own) N=tipped(N,wx,wy,ux,uy,textureGrad(sampler2D(TEX(1),smpR),v.uv,ux*lk,uy*lk).rgb*2-1);
    if(ob.kind==1) leathers(v.b,bw,bx,by,int(v.mr.w*255+.5f),TEX(0),ob,c,N,rough,coat);
    if(ob.kind==6&&v.mr.w<.5f) worn(v.w,abs(wx)+abs(wy),normalize(v.n),metal,c,N,rough);
    if(ob.kind==3){ float l=lum(c); c=mix(c,ob.tint.rgb*(.35f+l*3),smoothstep(.02f,.06f,l)*.0f); }
    if(lens){ const float red=smoothstep(1.6f,3.f,c.r/max(c.g,.01f)); const bool rear=v.mr.z<.17f; if(rear&&(ob.tex&1)==0) c=float3(.45f,.012f,.010f); const float on=rear?((ob.tex&1)!=0?red:1.f)*(.10f*ob.tint2.y+.55f*ob.tint2.x):.30f*ob.tint2.y; metal=0; rough=.05f; coat=1; ao=1; if(on>.02f){ type=1; coat=on; if(rear) c=max(c,float3(.30f,.010f,.008f))*float3(1,.25f,.25f); else c=max(c,.35f*(float3(1))); } }          // the lamp of a car: glass, which only glows when it is switched on
    else if(v.mr.w>.99f&&(ob.kind==0||ob.kind==6)){ type=1; coat=v.mr.z*(ob.kind==0?1-.93f*ob.tint2.y:1); if(c.r>c.g*6){ float st=smoothstep(.25f,.5f,fabs(fract(v.b.y*70)-.5f)*2); coat*=(.35f+1.5f*ob.tint2.x)*(.45f+.55f*st); } }                          // a lamp: its brightness travels in the coat channel
    // very small shiny details would sparkle: soften them when they are smaller than a pixel
    float3 dn=fwidth(N); rough=sqrt(saturate(rough*rough+min(dot(dn,dn)*.25f,.12f)));
    if(FRAME.art.x==1) c=ob.kind==1||ob.kind==3||ob.tint2.z>.5f?float3(1,.09f,0):(float3(0));
    return GB(float4(sqrt(saturate(c)),ao),float4(N,clamp(rough,.045f,1.f)),float4(metal,coat,trans,type),motion(v.w,v.pw));
}
layout(location=0) in float3 i_w; layout(location=1) in float3 i_pw; layout(location=2) in float3 i_n; layout(location=3) in float3 i_b; layout(location=4) in float2 i_uv; layout(location=5) in float4 i_col; layout(location=6) in float4 i_mr; layout(location=0) out float4 c0; layout(location=1) out float4 c1; layout(location=2) out float4 c2; layout(location=3) out float2 c3;
void main(){ VO v; v.pos=gl_FragCoord; v.w=i_w; v.pw=i_pw; v.n=i_n; v.b=i_b; v.uv=i_uv; v.col=i_col; v.mr=i_mr; GB r=mesh_fs(v); c0=r.albedo; c1=r.normal; c2=r.mat; c3=r.vel; }
#endif

// ================= smoke, dust, sparks and the glow round lamps; drawn after the lighting
struct SO { float4 pos; float2 q; float4 col; float4 misc; float depth; };
#ifdef E_sprite_vs
SO sprite_vs(uint id,uint in_){
    Sprite s=SpriteR(SB(1)).v[in_]; float2 q=float2((0x32>>id)&1,(0x2C>>id)&1)*2-1; float3 c=s.pos.xyz; float cs=cos(s.misc.x),sn=sin(s.misc.x); float2 r=float2(q.x*cs-q.y*sn,q.x*sn+q.y*cs)*s.pos.w*float2(1,1); if(s.misc.y>1.5f){ r=float2(q.x*s.misc.z,q.y); r=float2(r.x*cs-r.y*sn,r.x*sn+r.y*cs)*s.pos.w; }
    float3 w=c+FRAME.right.xyz*r.x+FRAME.up.xyz*r.y; if(s.misc.y>2.5f){ float3 N=s.col.xyz, d=float3(sn,0,cs), T=normalize(d-N*dot(d,N)); w=c+(T*q.y*s.misc.z+cross(N,T)*q.x)*s.pos.w+N*.008f; }          // kind 3 lies flat on the road
    return SO(mul(FRAME.viewProj,float4(w,1)),q,s.col,s.misc,dot(w-FRAME.eye.xyz,FRAME.fwd.xyz));
}
layout(location=0) out float2 o_q; layout(location=1) out float4 o_col; layout(location=2) out float4 o_misc; layout(location=3) out float o_depth;
void main(){ SO o=sprite_vs(uint(gl_VertexIndex),uint(gl_InstanceIndex)); gl_Position=o.pos; o_q=o.q; o_col=o.col; o_misc=o.misc; o_depth=o.depth; }
#endif
#ifdef E_sprite_fs
float4 sprite_fs(SO v){
    float r=length(v.q); if(r>1) discard; float zz=texelFetch(TEX(0),ivec2((uint2(v.pos.xy))),0).r, dz=.1f/max(zz,1e-6f)-v.depth;
    if(v.misc.y>2.5f){ float k=1-r*r; return float4(0,0,0,k*sqrt(k)*v.col.a*smoothstep(-.050f,-.012f,dz)*smoothstep(.30f,.10f,dz)); }          // where a tyre presses on the road hardly any light gets in
    if(v.misc.y>.5f){ float g=v.misc.y>1.5f?smoothstep(1.f,.0f,r):pow(1-r,2.6f); return float4(v.col.rgb*g*v.col.a*(v.misc.y>1.5f?step(0.f,dz):smoothstep(-.8f,.2f,dz)),0); }
    float n=texture(sampler2D(TEX(1),smpR),v.q*.21f+v.misc.w).r*.62f+texture(sampler2D(TEX(1),smpR),v.q*.55f+v.misc.w*1.7f).g*.38f, a=smoothstep(1.f,.25f,r+(n-.5f)*1.15f)*v.col.a*saturate(dz/.7f); return float4(v.col.rgb*(.72f+.56f*n)*a,a);
}
layout(location=0) in float2 i_q; layout(location=1) in float4 i_col; layout(location=2) in float4 i_misc; layout(location=3) in float i_depth; layout(location=0) out float4 c0;
void main(){ SO v; v.pos=gl_FragCoord; v.q=i_q; v.col=i_col; v.misc=i_misc; v.depth=i_depth; c0=sprite_fs(v); }
#endif

// ================= overhead wires: ribbons that face the camera. One thinner than a pixel is drawn a pixel wide and lets the sky through
struct WireO { float4 pos; float3 w; float side; float half_; float px; float r; float d; float depth; };
struct WireP { float4 c; float2 vel; };
#ifdef E_wire_vs
WireO wire_vs(uint id){
    VtxU v=vtx(VtxR(SB(2)).v[id]); float3 p=(float3(v.p)), e=p-FRAME.eye.xyz; float d=length(e), r=float(v.jn.x)*.001f, px=d*1.25f*FRAME.inres.w, h=r+px, s=v.uv.x*2-1; p+=normalize(cross((float3(v.n)),e))*(s*h);
    return WireO(mul(FRAME.viewProj,float4(p,1)),p,s,h,px,r,d,dot(p-FRAME.eye.xyz,FRAME.fwd.xyz));
}
layout(location=0) out float3 o_w; layout(location=1) out float o_side; layout(location=2) out float o_half_; layout(location=3) out float o_px; layout(location=4) out float o_r; layout(location=5) out float o_d; layout(location=6) out float o_depth;
void main(){ WireO o=wire_vs(uint(gl_VertexIndex)); gl_Position=o.pos; o_w=o.w; o_side=o.side; o_half_=o.half_; o_px=o.px; o_r=o.r; o_d=o.d; o_depth=o.depth; }
#endif
#ifdef E_wire_fs
WireP wire_fs(WireO v){
    float z=texelFetch(TEX(0),ivec2((uint2(v.pos.xy))),0).r; if(z>0&&.1f/z<v.depth) discard; float a=saturate(v.half_*(1-fabs(v.side))/v.px)*min(1.f,3.4f*v.r/v.px)*.92f*smoothstep(420.f,120.f,v.d); if(a<.004f) discard; return WireP(float4(0,0,0,a),motion(v.w,v.w));
}
layout(location=0) in float3 i_w; layout(location=1) in float i_side; layout(location=2) in float i_half_; layout(location=3) in float i_px; layout(location=4) in float i_r; layout(location=5) in float i_d; layout(location=6) in float i_depth; layout(location=0) out float4 c0; layout(location=1) out float2 c1;
void main(){ WireO v; v.pos=gl_FragCoord; v.w=i_w; v.side=i_side; v.half_=i_half_; v.px=i_px; v.r=i_r; v.d=i_d; v.depth=i_depth; WireP r=wire_fs(v); c0=r.c; c1=r.vel; }
#endif

// ================= rain: seven thousand drops in a box that travels with the camera, each a thin line, lit by the lamps around it
struct RainO { float4 pos; float2 q; float3 c; float depth; };
struct LampCell { uint id2[6]; };
READS(CellR,LampCell);
uint lampId(LampCell c,int i){ i=min(i,11); return (c.id2[i>>1]>>((i&1)*16))&65535u; }
#ifdef E_rain_vs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { float4 cam_; };
RainO rain_vs(uint id,uint in_){ const float4 cam=C1_(SB(1)).cam_;
    int k=int(in_); float near_=k%3==0?.42f:1, h4=h01(k,4); float3 B=float3(30,16,30)*near_, h=float3(h01(k,1),h01(k,2),h01(k,3)), v=float3(1.5f,-8.8f,.7f)*(.82f+.36f*h4), c=FRAME.eye.xyz+FRAME.fwd.xyz*B.z*.40f, p=h*B+v*fmod(FRAME.eye.w,600.f); p=c+(fract((p-c)/B)-.5f)*B; float3 rel=v-cam.xyz, dl=rel*.0105f; float d=distance(p,FRAME.eye.xyz), w=max(.0022f,d*.00052f); float2 q=float2((0x32>>id)&1,(0x2C>>id)&1)*2-1; float3 sd=normalize(cross(dl,p-FRAME.eye.xyz)), x=p+dl*(q.y*.5f)+sd*(q.x*w);
    float3 L=float3(.030f,.033f,.042f); int2 cl=(int2((p.xz-FRAME.map.xy)/16)); if(allAboveEq(cl,0)&&allBelow(cl,512)){ LampCell z=CellR(SB(3)).v[cl.y*512+cl.x]; for(int i=0;i<12&&lampId(z,i)!=65535;i++){ Light l=LightR(SB(2)).v[lampId(z,i)]; float3 e=l.posR.xyz-p; float r2=dot(e,e),R2=l.posR.w*l.posR.w; if(r2<R2){ float a=1-r2/R2; L+=l.col.rgb*(a*a/(r2+1.5f)*.050f); } } }
    float fade=smoothstep(.35f,1.3f,d)*cam.w*min(1.f,.0045f/w*.5f+.25f)*(cl.x>=0?1.f:0.f); return RainO(mul(FRAME.viewProj,float4(x,1)),q,min(L,(float3(3)))*fade*(.5f+.7f*h4),dot(x-FRAME.eye.xyz,FRAME.fwd.xyz));
}
layout(location=0) out float2 o_q; layout(location=1) out float3 o_c; layout(location=2) out float o_depth;
void main(){ RainO o=rain_vs(uint(gl_VertexIndex),uint(gl_InstanceIndex)); gl_Position=o.pos; o_q=o.q; o_c=o.c; o_depth=o.depth; }
#endif
#ifdef E_rain_fs
float4 rain_fs(RainO v){   float z=texelFetch(TEX(0),ivec2((uint2(v.pos.xy))),0).r; if(z>0&&.1f/z<v.depth) discard; return float4(v.c*(1-v.q.x*v.q.x)*(1-v.q.y*v.q.y),0); }
layout(location=0) in float2 i_q; layout(location=1) in float3 i_c; layout(location=2) in float i_depth; layout(location=0) out float4 c0;
void main(){ RainO v; v.pos=gl_FragCoord; v.q=i_q; v.c=i_c; v.depth=i_depth; c0=rain_fs(v); }
#endif

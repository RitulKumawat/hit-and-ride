// ================= the city at night. A building is a few flat walls; the recessed windows, the rooms behind them, shops and shutters are worked out here, dot by dot
struct GBE { float4 albedo; float4 normal; float4 mat; float2 vel; float4 em; };      // the same as GB, plus light the thing gives off itself
struct BO { float4 pos; float3 w; float3 n; float2 uv; float3 tint; uint4 a; uint4 b; uint4 m; uint style; };
#ifdef E_wall_vs
BO wall_vs(uint id){   VtxU v=vtx(VtxR(SB(2)).v[id]); float3 w=v.p, c=(float3(v.col.rgb))/255; return BO(mul(FRAME.viewProj,float4(w,1)),w,(float3(v.n)),v.uv,c*c,v.jn,v.wt,v.mr,v.col.w); }
layout(location=0) out float3 o_w; layout(location=1) out float3 o_n; layout(location=2) out float2 o_uv; layout(location=3) flat out float3 o_tint; layout(location=4) flat out uint4 o_a; layout(location=5) flat out uint4 o_b; layout(location=6) flat out uint4 o_m; layout(location=7) flat out uint o_style;
void main(){ BO o=wall_vs(uint(gl_VertexIndex)); gl_Position=o.pos; o_w=o.w; o_n=o.n; o_uv=o.uv; o_tint=o.tint; o_a=o.a; o_b=o.b; o_m=o.m; o_style=o.style; }
#endif

float3 bulb(float h){ return h<.48f?float3(1,.56,.23):h<.76f?float3(1,.73,.44):h<.93f?float3(.80,.91,1):h<.972f?float3(.26,.48,1):float3(1,.20,.58); }      // warm, neutral, cool, television, party
float3 wares(float h){ float a=h*6.2831853f; float3 c=saturate(.42f+.40f*cos(float3(a,a+2.2f,a+4.1f))); return mix((float3(lum(c))),c,.42f)*float3(1.04f,1,.92f); }
// what you see when you look into a box-shaped room. o = where the view enters: metres from the left wall, from the floor, from the glass; r = direction; sz = size of the room
float3 room(float3 o,float3 r,float3 sz,int2 id,int kind,float time){
    float3 s=mix(float3(-1),float3(1),greaterThan(r,float3(0))), e=(float3(s.x>0?sz.x:0,s.y>0?sz.y:0,sz.z)-o)/(s*max(fabs(r),1e-4f)); float t=min(e.x,min(e.y,e.z)); int face=t==e.z?2:t==e.y?1:0; float h1=h01(id.x*7+kind*977,id.y*3+1), h2=h01(id.x*5+3,id.y*11+kind), h3=h01(id.x+41,id.y*7+19);
    float zf=kind==2?1.6f+2*h2:kind==1?1.5f:sz.z*(.45f+.35f*h2), tf=(zf-o.z)/r.z; float3 c=float3(0), glow=float3(0); bool hit=false; float3 p;
    if(tf<t){ p=o+r*tf; float x=p.x, y=p.y;                                                                        // one row of furniture standing in the room
        if(kind==1){ float k=floor(x/1.7f), u=fract(x/1.7f)-.5f; if(y<.74f&&fabs(u)<.44f){ hit=true; c=float3(.30,.27,.24); } else if(y>.86f&&y<1.25f&&fabs(u)<.17f){ hit=true; c=float3(.02f); if(h01(int(k)+id.x*3,id.y)<.35f) glow=float3(.20,.34,.55)*.8f; } else if(fabs(u-.02f)<.12f&&y<1.12f&&h01(int(k)+7,id.y+id.x)<.5f){ hit=true; c=(float3(.03)); } }
        else if(kind==0){ float w0=sz.x*(.15f+.5f*h1), w1=w0+1.5f+h3, top=h3<.5f?.82f:.62f; if(x>w0&&x<w1&&y<top-.10f*step(.25f,fract((x-w0)/.75f))){ hit=true; c=mix(float3(.30,.12,.08),float3(.10,.16,.20),h2); } else if(h2>.62f&&length(float2(x-w1-.45f,(y-1.15f)*.7f))<.36f&&vnoise(x*9,y*9)>.42f){ hit=true; c=float3(.05,.12,.04); } else if(h1>.955f&&(length(float2(x-w0+.6f,y-1.62f))<.12f||(fabs(x-w0+.6f)<.21f-.05f*fabs(y-1.1f)&&y<1.48f))){ hit=true; c=float3(.03,.028,.03); } }
        else if(kind==2){ if(y<.98f&&x>sz.x*.12f&&x<sz.x*(.45f+.4f*h1)){ hit=true; c=mix(float3(.22,.12,.06),(float3(.35)),h3); if(y>.90f) c*=1.6f; } else if(h3>.4f&&x>sz.x*.62f&&fabs(fract(x/.8f)-.5f)<.17f&&y<1.62f&&y>.2f){ hit=true; c=wares(h01(int(x/.8f),id.x+9))*.6f; } }
        if(hit) t=tf; }
    if(!hit){ p=o+r*t; float2 q=face==2?p.xy:p.zy;
        if(face==1&&r.y>0){ c=float3(.72f); if(kind==1){ float2 g=fract(p.xz/float2(1.8f,2.4f)); if(g.x>.32f&&g.x<.68f&&g.y>.12f&&g.y<.88f) glow=float3(2.6f); } if(kind>=2){ float2 g=fract(p.xz/float2(1.3f,1.3f))-.5f; if(length(g)<(kind==3?.10f:.16f)) glow=float3(4.5f); } }
        else if(face==1){ c=kind==0?float3(.20,.12,.07):kind==1?float3(.13,.14,.17):float3(.33,.31,.29); if(kind>=2) c*=.8f+.35f*step(.5f,fract((floor(p.x/.6f)+floor(p.z/.6f))*.5f)); }
        else if(kind==0){ c=h2<.4f?float3(.66,.54,.42):h2<.7f?float3(.40,.48,.44):h2<.88f?float3(.56,.33,.26):float3(.62,.60,.56); if(face==2){ float x0=sz.x*(.25f+.5f*h3); if(fabs(q.x-x0)<.42f&&fabs(q.y-1.62f)<.28f) c=fabs(q.x-x0)<.37f&&fabs(q.y-1.62f)<.23f?wares(h1)*.6f:(float3(.04)); if(h1<.45f&&fabs(q.x-sz.x*.85f)<.46f&&q.y<2.05f) c=float3(.30,.21,.14); } }
        else if(kind==1){ c=float3(.62,.63,.64); if(face==2&&fract(q.x/3.1f)<.30f&&q.y<2.1f) c=float3(.22,.17,.13); }
        else if(kind==2){ float row=floor(q.y/.44f), sy=fract(q.y/.44f), u=q.x/.17f; if(q.y<2.2f&&h1<.78f){ float h=h01(int(floor(u))+id.x*31,int(row)+id.y*5+face*3); c=sy>.92f||sy<.04f?(float3(.5)):sy<.45f+.40f*h&&fract(u)>.10f?wares(h01(int(floor(u/3))+id.x*3,int(row)+face)+h*.12f)*(.7f+.4f*h):float3(.09,.085,.08); } else { c=mix(float3(.60,.56,.50),wares(h2)*.7f,.55f); if(q.y>2.35f&&q.y<2.9f&&h3>.3f) glow=wares(h3)*.9f; } }
        else { c=float3(.52,.43,.33); if(fract(q.x/3.4f)<.12f) c*=.55f; if(face==2&&fabs(q.x-sz.x*.5f)<2.2f){ c=q.y<1.1f?float3(.12,.08,.05):c; if(q.y>1.9f&&q.y<2.5f) glow=float3(1,.72,.38)*1.5f; } } }
    float3 L=float3(sz.x*.5f,sz.y-.3f,sz.z*(kind==0?.5f:.4f))-p; float d2=dot(L,L), at=(kind==0?1.15f:1.f)/(1+d2*(kind==0?.20f:.055f)); if(kind==0){ float b=dot(o+r*max(0.f,dot(float3(sz.x*.5f,sz.y-.55f,sz.z*.5f)-o,r)/dot(r,r))-float3(sz.x*.5f,sz.y-.55f,sz.z*.5f),float3(1)); float3 cc=float3(sz.x*.5f,sz.y-.55f,sz.z*.5f)-o; float tt=dot(cc,r)/dot(r,r); if(!hit&&tt>0&&tt<t&&length(o+r*tt-cc)<.17f) glow=float3(5); b=0; }
    return c*at+glow*.55f;
}

bool onAt(int style,int seed,float lit,float2 g,int salt){ float h=h01(int(g.x)+seed*131+salt*17,int(g.y)*3+seed+salt); if(style==0) return h<lit; float fl=h01(seed*7+salt,int(g.y)+91); return h<(fl<lit*.8f?.80f:lit*.30f); }
#ifdef STAGE_FS
float4 wallTex(int m,int n,float2 u,float2 x,float2 y){ if(n==0){ if(m==0) return textureGrad(sampler2D(TEX(0),smpG),u,x,y); if(m==1) return textureGrad(sampler2D(TEX(2),smpG),u,x,y); if(m==2) return textureGrad(sampler2D(TEX(4),smpG),u,x,y); return textureGrad(sampler2D(TEX(6),smpG),u,x,y); } if(m==0) return textureGrad(sampler2D(TEX(1),smpG),u,x,y); if(m==1) return textureGrad(sampler2D(TEX(3),smpG),u,x,y); if(m==2) return textureGrad(sampler2D(TEX(5),smpG),u,x,y); return textureGrad(sampler2D(TEX(7),smpG),u,x,y); }
#endif
#ifdef E_wall_fs
GBE wall_fs(BO v){
    const float3 up=float3(0,1,0); float3 N=normalize(v.n), vd=normalize(v.w-FRAME.eye.xyz); float lb=FRAME.roadc.w, time=FRAME.eye.w; const float2 pw_=float2(v.uv.x*v.a.w*.04f,v.uv.y), px_=dfdx(pw_), py_=dfdy(pw_), fw=max(fwidth(pw_),1e-4f), rx_=dfdx(v.w.xz), ry_=dfdy(v.w.xz); const float gb=exp2(lb); GBE o; o.vel=motion(v.w,v.w); o.em=float4(0); o.mat=float4(0);
    if(N.y>.5f){ float3 nz=textureGrad(sampler2D(TEX(10),smpR),v.w.xz/9,rx_/9,ry_/9).rgb; float pud=smoothstep(.54f,.66f,nz.r)*FRAME.look.x; o.albedo=float4(sqrt(float3(.040,.040,.043)*(.6f+.8f*nz.g)*(1-.4f*pud)),1); o.normal=float4(N,mix(.82f,.07f,pud)); return o; }
    float3 tg=normalize(cross(N,up)), r=float3(dot(vd,tg),vd.y,max(.03f,-dot(vd,N))); int seed=int(v.a.x), nf=int(v.m.x), style=int(v.style&15), mat=int(v.m.z&3), gk=int(v.b.w); float FH=v.a.z*.02f, BW=v.a.w*.04f, GH=v.b.z*.04f, lit=v.a.y/255.f; float2 p=float2(v.uv.x*BW,v.uv.y);
    // the wall itself
    const float tk=(mat==0?.40f:.27f)*gb; float2 tu=float2(p.x+seed*.37f,-p.y)*(mat==0?.40f:.27f); float3 a=wallTex(mat,0,tu,tk*px_*float2(1,-1),tk*py_*float2(1,-1)).rgb; float4 nr=wallTex(mat,1,tu,tk*px_*float2(1,-1),tk*py_*float2(1,-1)); float str=textureGrad(sampler2D(TEX(10),smpR),float2(p.x/4.7f+seed*.13f,p.y/53),px_/float2(4.7f,53),py_/float2(4.7f,53)).g, blot=textureGrad(sampler2D(TEX(10),smpR),p/19+seed*.31f,px_/19,py_/19).r; a=a*v.tint*(.60f+.75f*str)*(.75f+.5f*blot); a*=mix(.55f,1.f,smoothstep(-.2f,1.4f,p.y+(blot-.5f)));
    float ao=nr.w, ro=clamp(nr.z-.25f*FRAME.look.x*smoothstep(3.f,.3f,p.y),.2f,1.f), me=0; float3 em=float3(0), n=normalize(N+(tg*(nr.x*2-1)+up*(nr.y*2-1))*.85f); if(style==2){ a=v.tint*.25f; ro=.24f; n=N; ao=1; }
    float y=p.y-GH;
    if(y>0&&y<nf*FH&&style!=3){
        float2 c=float2(floor(v.uv.x),floor(y/FH)); float hw=BW*v.b.x/510.f, y0=FH*v.m.w/255.f, y1=min(FH-.10f,y0+FH*v.b.y/255.f), dp=v.m.y*.01f, area=(2*hw/BW)*((y1-y0)/FH), k=saturate(max(fw.x/BW,fw.y/FH)*2.3f-.45f); int span=style==0?1+int(h01(seed,int(c.y))*1.8f):3; float B=style==0?.62f:.50f;
        if(k<1){ float2 q=float2((fract(v.uv.x)-.5f)*BW,y-c.y*FH);
            if(fabs(q.x)<hw&&q.y>y0&&q.y<y1){ float2 g=q+r.xy/r.z*dp; float fr=.055f, cx=fabs(q.x);
                if(fabs(g.x)>hw||g.y<y0||g.y>y1){ float tx=(r.x>0?hw-q.x:hw+q.x)/max(fabs(r.x),1e-4f), ty=(r.y>0?y1-q.y:q.y-y0)/max(fabs(r.y),1e-4f); a*=1.1f; if(tx<ty){ n=r.x>0?-tg:tg; ao*=.62f; } else if(r.y>0){ n=-up; ao*=.35f; } else { n=up; ao*=.85f; a=mix(a,float3(.20,.19,.18),.5f); ro=.35f; } }
                else { float bx=hw-fabs(g.x), by=min(g.y-y0,y1-g.y); bool sash=style==0&&(((seed>>1)&1)!=0?fabs(g.x)<.028f:fabs(g.y-mix(y0,y1,.55f))<.028f); if(style==1&&fabs(fract(g.x/1.35f)-.5f)>.482f) sash=true;
                    if(min(bx,by)<(style==2?.035f:fr)||sash){ a=style==0&&(seed&1)!=0?float3(.42,.41,.38):float3(.035,.035,.038); n=N; ro=.42f; ao=.8f; me=style==2?.6f:0; }
                    else { int rx=int(floor(c.x/span)); int2 id=int2(rx+seed*59,int(c.y)); bool L=onAt(style,seed,lit,float2(rx,c.y),0); float h=h01(id.x*3+11,id.y*5+7), bri=.45f+1.1f*h01(id.x+5,id.y+77); float3 tone=style==0?bulb(h):mix(float3(1,.86,.66),float3(.80,.92,1),step(.45f,h01(seed,3))); float3 sz=float3(span*BW,FH-.12f,style==0?4.2f:6.5f), oo=float3(g.x+(c.x-rx*span+.5f)*BW,g.y,0);
                        if(tone.b>.9f&&tone.r<.4f) bri*=.55f+.45f*vnoise(time*3.1f,float(id.x%97));                                                          // somebody is watching television
                        a=float3(.012,.014,.016); ro=.05f; ao=1; float wob=h01(int(c.x)+seed,int(c.y)+5)-.5f, wo2=h01(int(c.x)+seed+9,int(c.y))-.5f; n=normalize(N+tg*wob*.030f+up*wo2*.030f+tg*(textureGrad(sampler2D(TEX(10),smpR),g/2.3f+seed,px_/2.3f,py_/2.3f).r-.5f)*.03f);
                        float open=style==0?(h01(id.x+int(c.x)*3,id.y+31)<.45f?1.2f:.15f+.75f*h01(int(c.x)+seed*3,id.y+13)):2; float blind=style!=0||h01(int(c.x)+seed*5,id.y+3)>.72f?y1-(y1-y0)*h01(int(c.x)+seed*7,id.y+23)*.8f:9;
                        if(fabs(g.x)>hw*open){ float fold=.62f+.38f*sin(g.x*52+wob*20); float3 cc=mix(float3(.62,.55,.45),wares(h01(id.x,3)),.35f); if(L) em=tone*cc*fold*.34f*bri*B; a=cc*.45f*fold; ro=.5f; }
                        else if(g.y>blind){ float sl=.55f+.45f*step(.35f,fract(g.y/.065f)); if(L) em=tone*.30f*sl*bri*B; a=float3(.16f*sl); ro=.5f; }
                        else if(L) em=room(oo,r,sz,id,style==0?0:1,time)*tone*bri*B*1.5f; else em=float3(.0020,.0026,.0040); } } } }
        if(k>0){ float lv=max(0.f,log2(max(fw.x/BW,fw.y/FH)*1.5f)), l0=floor(lv); float3 av[2]; for(int j=0;j<2;j++){ float s=exp2(l0+j); float2 gc=floor(float2(v.uv.x,y/FH)/s); int jj=int(l0)+j; float h=h01(int(gc.x)+seed*131+jj*7,int(gc.y)*3+seed+jj), v0=mix(lit*.8f,float(onAt(style,seed,lit,gc,jj+3)),1/(1+.55f*(s-1))); av[j]=(style==0?bulb(h):mix(float3(1,.86,.66),float3(.80,.92,1),step(.45f,h01(seed,3))))*v0; }
            em=mix(em,mix(av[0],av[1],lv-l0)*area*B*1.05f,k); a=mix(a,v.tint*.16f*(1-area),k); ro=mix(ro,.45f,k); n=normalize(mix(n,N,k)); ao=mix(ao,.9f,k); me*=1-k; }
    }
    else if(p.y<GH&&p.y>-.3f&&gk>0){                                                                                        // street level: shops, shutters, entrance halls
        float nb=gk==2?8:max(1,v.style>>4), u=floor(v.uv.x/nb), n1=ceil(v.uv.x/nb), W=nb*BW, x=(v.uv.x-u*nb)*BW, h=h01(int(u)+seed*17,3), top=gk==2?GH-.9f:min(GH-1.15f,3.05f), pier=gk==2?.18f:.28f;  bool open=gk==2||h<.72f;
        float3 paint=gk==2?float3(.05,.048,.045):h01(int(u)+seed,8)<.35f?float3(.030,.034,.038):mix(float3(.10,.028,.022),float3(.022,.055,.050),h01(int(u)+seed,9));
        if(gk!=3||open){ a=mix(a*.7f,paint*(.8f+.4f*str),.86f); ro=.38f; n=normalize(mix(n,N,.7f)); }
        if(x>pier&&x<W-pier&&p.y<top&&p.y>.10f){
            if(open){ float dp=.22f; float2 g=float2(x,p.y)+r.xy/r.z*dp; float dx0=pier+(W-2*pier-1.1f)*(h01(int(u)+seed*3,6)<.5f?.04f:.94f), ds=g.x-dx0; bool door=ds>0&&ds<1.1f&&gk!=2; float mw=gk==2?2.4f:1.55f;
                if(g.x<pier||g.x>W-pier){ n=r.x>0?-tg:tg; ao*=.6f; } else if(g.y>top){ n=-up; ao*=.4f; }
                else if((!door&&g.y<(gk==2?.12f:.46f))||(door&&g.y<.16f)){ a=paint*1.3f; ro=.35f; n=N; }
                else if(fract((g.x-pier)/mw)<.045f/mw*1.4f||fabs(g.y-2.42f)<.028f||(door&&(ds<.06f||ds>1.04f||fabs(g.y-1.05f)<.03f))){ a=float3(.05,.05,.052); me=.5f; ro=.35f; n=N; }
                else { int2 id=int2(int(u)+seed*23,gk); float bri=.75f+.8f*h01(id.x,44); float hl=h01(id.x,49); float3 tone=gk==2?(hl<.45f?float3(1,.76,.50):hl<.66f?float3(.80,.90,1):hl<.80f?float3(.30,.85,.95):hl<.90f?float3(1,.36,.62):float3(1,.56,.24))*(.42f+.40f*h01(id.x,51)):h01(id.x,45)<.5f?float3(1,.80,.55):h01(id.x,46)<.7f?float3(.86,.94,1):mix(float3(1,.30,.55),float3(.35,.65,1),h01(id.x,47)); em=room(float3(g.x-pier,g.y,0),r,float3(W-2*pier,top+.25f,gk==2?9:6.5f),id,gk==2?3:2,time)*tone*bri*1.35f; a=float3(.012f); ro=.05f; ao=1; n=normalize(N+tg*(h01(int((g.x-pier)/mw),seed)-.5f)*.02f);
                    if(gk==1&&h01(id.x,50)>.5f&&fabs(g.y-1.62f)<.24f&&fract((g.x-pier)/mw)>.2f&&fract((g.x-pier)/mw)<.8f){ float st=textureGrad(sampler2D(TEX(10),smpR),g*float2(.35,.6)+h,px_*float2(.35,.6),py_*float2(.35,.6)).b; if(st>.60f){ a=float3(.55,.52,.46); em*=.25f; ro=.6f; } } } }
            else { float w=p.y/.092f, cw=cos(w*6.2831853f), fade=saturate(1.4f-fw.y/.046f); n=normalize(N+up*cw*.62f*fade); a=mix(float3(.26,.27,.28),float3(.30,.22,.14),smoothstep(.45f,.7f,str))*(.75f+.25f*sin(w*6.2831853f)*fade); float3 q3=textureGrad(sampler2D(TEX(10),smpR),float2(x,p.y)/3.1f+h*7,px_/3.1f,py_/3.1f).rgb; float sp=smoothstep(.055f,.030f,fabs(q3.r-.5f))*step(.35f,h01(int(u)+seed,12))*smoothstep(.3f,.6f,p.y)*smoothstep(2.6f,2.1f,p.y); a=mix(a,wares(h01(int(u)+seed,13))*.8f,sp*.85f); ro=.45f; me=.35f*(1-sp); ao=.9f; } }
        else if(p.y>top) ao*=.8f;
    }
    if(p.y<0) a*=.5f;
    float3 dn=fwidth(n); ro=sqrt(saturate(ro*ro+min(dot(dn,dn)*.25f,.10f)));
    o.albedo=float4(sqrt(saturate(a)),ao); o.normal=float4(n,clamp(ro,.045f,1.f)); o.mat=float4(me,0,0,0); o.em=float4(em,1); return o;
}
layout(location=0) in float3 i_w; layout(location=1) in float3 i_n; layout(location=2) in float2 i_uv; layout(location=3) flat in float3 i_tint; layout(location=4) flat in uint4 i_a; layout(location=5) flat in uint4 i_b; layout(location=6) flat in uint4 i_m; layout(location=7) flat in uint i_style; layout(location=0) out float4 c0; layout(location=1) out float4 c1; layout(location=2) out float4 c2; layout(location=3) out float2 c3; layout(location=4) out float4 c4;
void main(){ BO v; v.pos=gl_FragCoord; v.w=i_w; v.n=i_n; v.uv=i_uv; v.tint=i_tint; v.a=i_a; v.b=i_b; v.m=i_m; v.style=i_style; GBE r=wall_fs(v); c0=r.albedo; c1=r.normal; c2=r.mat; c3=r.vel; c4=r.em; }
#endif
// signs that glow: neon letters, light boxes, screens. mr = kind (0 steady, 1 tired tube, 2 screen that changes its advert), which one, brightness
#ifdef E_neon_fs
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { Obj ob_; };
GBE neon_fs(VO v){ const Obj ob=C1_(SB(1)).ob_;
    float t=FRAME.eye.w, on=1; float2 uv=v.uv; float3 N=normalize(v.n); int kind=int(v.mr.x*255+.5f); float id=v.mr.y*255;
    if(kind==1){ float n=vnoise(t*2.3f,id), b=vnoise(t*31,id+7); on=n>.60f?step(.45f,b)*.8f+.2f:1; }
    if(kind==2){ float k=t/5.5f+id*.37f; uv.x=fract(uv.x+.25f*floor(k)); on=smoothstep(0.f,.06f,fract(k)); }
    float3 c=texture(sampler2D(TEX(0),smpR),uv,FRAME.roadc.w-.4f).rgb; if(kind==2){ float d=distance(v.w,FRAME.eye.xyz); float2 g=fract(v.uv*float2(2048,2048)/3.f)-.5f; c*=mix(1.f,smoothstep(.62f,.25f,length(g))*1.7f,smoothstep(26.f,9.f,d)); }
    return GBE(float4(sqrt(c*.12f+.006f),1),float4(N,.30f),(float4(0)),motion(v.w,v.pw),float4(c*on*v.mr.z*14,1));
}
layout(location=0) in float3 i_w; layout(location=1) in float3 i_pw; layout(location=2) in float3 i_n; layout(location=3) in float3 i_b; layout(location=4) in float2 i_uv; layout(location=5) in float4 i_col; layout(location=6) in float4 i_mr; layout(location=0) out float4 c0; layout(location=1) out float4 c1; layout(location=2) out float4 c2; layout(location=3) out float2 c3; layout(location=4) out float4 c4;
void main(){ VO v; v.pos=gl_FragCoord; v.w=i_w; v.pw=i_pw; v.n=i_n; v.b=i_b; v.uv=i_uv; v.col=i_col; v.mr=i_mr; GBE r=neon_fs(v); c0=r.albedo; c1=r.normal; c2=r.mat; c3=r.vel; c4=r.em; }
#endif

// ================= after the lighting: bloom, motion blur, sharpening, film look
#ifdef E_bloom_down
Texture2D<float4> s:register(t0);
RWTexture2D<float4> o:register(u1);
cbuffer cb0:register(b0){ int first_; }
[numthreads(8,8,1)]
void bloom_down(uint3 tid_:SV_DispatchThreadID){ uint2 g=tid_.xy;  float2 r=1/dimW(o), uv=(((float2)(g))+.5)*r; float3 c=0; float W=0; const float2 k[5]={((float2)(0)),float2(-1,-1),float2(1,-1),float2(-1,1),float2(1,1)}; for(int i=0;i<5;i++){ float3 x=s.SampleLevel(smpC,uv+k[i]*r*.75,0).rgb; float w=(i?1.f:2.f); if(first_){ x=min(x,60.f); w/=1+max3(x.r,x.g,x.b)*.25f; } c+=x*w; W+=w; } o[g]=float4(c/W,1); }
#endif
#ifdef E_bloom_up
Texture2D<float4> s:register(t0);
Texture2D<float4> cur:register(t1);
RWTexture2D<float4> o:register(u2);
[numthreads(8,8,1)]
void bloom_up(uint3 tid_:SV_DispatchThreadID){ uint2 g=tid_.xy;  float2 r=1/dimW(o), uv=(((float2)(g))+.5)*r; float3 c=0; for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++) c+=s.SampleLevel(smpC,uv+float2(x,y)*r*1.6,0).rgb*(2-abs(x))*(2-abs(y))/16.f; o[g]=float4(cur.Load(int3(g,0)).rgb*.45f+c*.62f,1); }
#endif
// the camera's light meter: how bright the whole picture is, judged like an eye does. st.x = the aperture now, st.y = the measured brightness
#ifdef E_meter
Texture2D<float4> s:register(t0);
RWStructuredBuffer<float4> st_:register(u0);
cbuffer cb1:register(b1){ float4 k; }
[numthreads(1,1,1)]
void meter(){           // k = the usual brightness of this road, how strongly to react, seconds passed (below 0 = a new shot)
    const float4 st=st_[0]; float sum=0,W=0; const uint w=uint(dimT(s).x),h=uint(dimT(s).y); for(uint y=0;y<h;y++) for(uint x=0;x<w;x++){ float2 q=(float2(x,y)+.5f)/float2(w,h)-.5f; float g=1-1.2f*dot(q,q); sum+=g*log2(max(lum(s.Load(int3(uint2(x,y),0)).rgb),1e-4f)); W+=g; }
    float L=exp2(sum/W), want=clamp(pow(k.x/L,k.y),.28f,1.45f); st_[0]=float4(k.z<0?want:mix(st.x,want,1-exp(-k.z*(want<st.x?2.6f:1.5f))),L,want,0); }
#endif
float3 aces(float3 c){ const float3x3 A=float3x3(float3(.59719,.07600,.02840),float3(.35458,.90834,.13383),float3(.04823,.01566,.83777)), B=float3x3(float3(1.60475,-.10208,-.00327),float3(-.53108,1.10813,-.07276),float3(-.07367,-.00605,1.07602)); c=mul(c,A); c=(c*(c+.0245786f)-.000090537f)/(c*(.983729f*c+.4329510f)+.238081f); return saturate(mul(c,B)); }
// film turns every bright colour into white. Half of the time we keep the colour: sunsets stay orange, neon stays neon
float3 film(float3 c){ const float p=max3(c.r,c.g,c.b)+1e-4f, q=aces(((float3)(p))).g; float3 keep=c/p*q; keep=mix(keep,((float3)(q)),.85f*smoothstep(2.2f,16.f,p)); return mix(aces(c),keep,.5f); }
float3 squash(float3 x){ return x/(1+max3(x.r,x.g,x.b)); }
float2 mvAt(Texture2D<float4> M,float2 ir,float2 q){ return M.Load(int3(((uint2)(saturate(q)*ir)),0)).xy; }
#ifdef E_post_fs
Texture2D<float4> C:register(t0);
Texture2D<float4> M:register(t1);
Texture2D<float4> Bl:register(t2);
Texture2D<float4> Bl3:register(t3);
StructuredBuffer<float4> eye_:register(t33);
float4 post_fs(FS v):SV_Target0{ 
    const float4 eye=eye_[0]; if(f.art.x==1) return float4(saturate(C.SampleLevel(smpC,v.uv,0).rgb),1);
    float2 uv=v.uv, sz=f.res.xy, ir=f.inres.xy-1;  float nz=ign(v.pos.xy,f.jitter.z); float2 vel=mvAt(M,ir,uv)*.16f; float len=length(vel*sz), cap=sz.y*.014f; if(len>cap) vel*=cap/len; len=min(len,cap);
    float3 c=C.SampleLevel(smpC,uv,0).rgb; float W=1, k1=sz.y/1080; if(len>.8f*k1){ int n=int(clamp(len/k1*.5f,6.f,16.f)); for(int i=0;i<n;i++){ float t=(i+.25f+.5f*nz)/n-.5f; float2 q=uv+vel*t; float w=saturate(length(mvAt(M,ir,q)*sz)*.16f/len*1.25f-.12f); c+=C.SampleLevel(smpC,q,0).rgb*w; W+=w; } } c/=W;
    { float2 px=1/sz; float3 A=squash(C.SampleLevel(smpC,uv+float2(0,-px.y),0).rgb),B=squash(C.SampleLevel(smpC,uv+float2(0,px.y),0).rgb),L=squash(C.SampleLevel(smpC,uv+float2(-px.x,0),0).rgb),Q=squash(C.SampleLevel(smpC,uv+float2(px.x,0),0).rgb),E=squash(c), mn=min(min(min(A,B),min(L,Q)),E), mx=max(max(max(A,B),max(L,Q)),E), amt=sqrt(saturate(min(mn,1-mx)/max(mx,1e-4f))); float g=-.19f*saturate(1.2f-len*.1f/k1)*amt.g; E=saturate((E+(A+B+L+Q)*g)/(1+4*g)); c=E/max(1-max3(E.r,E.g,E.b),1e-3f); }
    c=mix(c,Bl.SampleLevel(smpC,uv,0).rgb,.055f); if(f.look.w>0) c=mix(c,Bl3.SampleLevel(smpC,uv,0).rgb,f.look.w); float2 q=uv-.5; c*=1-.55f*dot(q,q)*1.25f; c=film(c*f.look.z*eye.x); { float l=lum(c); c=mix(((float3)(l)),c,1.10f); c*=mix(float3(1.0f,.99f,.985f),float3(1.02f,1.0f,.965f),smoothstep(.02f,.45f,l)); c=mix(c,c*c*(3-2*c),.22f); }
    float gr=h01(int(v.pos.x)+int(f.jitter.z)*37,int(v.pos.y)+int(f.jitter.z)*91)-.5f; c=sqrt(c); c=max(c+gr*.012f,0.f); return float4(c*c,1);
}
#endif

// ================= menus and dials: rounded boxes, letters, pictures
struct UO { float4 pos:SV_Position; float2 uv:TEXCOORD0; float2 q:TEXCOORD1; float4 col:TEXCOORD2; float4 box:TEXCOORD3; float4 kind:TEXCOORD4; };
#ifdef E_ui_vs
StructuredBuffer<UIV> V:register(t32);
cbuffer cb1:register(b1){ float2 size; }
UO ui_vs(uint id:SV_VertexID){  UIV v=V[id]; { UO o_={float4(v.pos.x/size.x*2-1,1-v.pos.y/size.y*2,0,1),v.uv,v.uv,v.col,v.box,v.kind}; return o_; } }
#endif
#ifdef E_ui_fs
Texture2D<float4> Font:register(t0);
Texture2DArray<float4> Pic:register(t1);
Texture2D<float4> Art:register(t2);
float4 ui_fs(UO v):SV_Target0{ 
    float4 c=v.col; float a=c.a; if(v.kind.x>2.5f){ float4 t=Art.SampleBias(smpC,v.uv,-.6f); return float4((c.rgb*t.r*(1-t.g)+v.box.rgb*t.g)*t.b*a,max(t.r,t.g)*a); }          // the painted name
    if(v.kind.x>.5f&&v.kind.x<1.5f) a*=Font.SampleLevel(smpC,v.uv,0).r;
    else { float2 b=v.box.xy, p=v.kind.x>1.5f?(v.q-.5f)*2*b:v.q; if(v.kind.x>1.5f){ float4 t=Pic.SampleLevel(smpC,float3(float2(v.kind.z+v.uv.x*(v.kind.w-v.kind.z),v.box.w>0?.5f+(v.uv.y-.5f)*v.box.w:v.uv.y),uint(v.kind.y)),0); if(v.kind.y>7.5f){ c.rgb*=t.rgb; a*=t.a; } else c.rgb*=t.rgb*(1-.88f*smoothstep(.52f,.90f,v.uv.y)); }          // darker at the bottom, where the name stands
        float2 d=fabs(p)-b+v.box.z; float s=length(max(d,0.f))+min(max(d.x,d.y),0.f)-v.box.z, w=max(fwidth(s),1e-4f); if(v.box.w>0&&v.kind.x<.5f&&v.kind.y>0) a*=saturate(.5f-s/w)*saturate(.5f+(s+v.kind.y)/w); else a*=v.box.w>0&&v.kind.x<.5f?smoothstep(0.f,-v.box.w,s):saturate(.5f-s/w); }
    return float4(c.rgb*a,a);                    // colours arrive linear; blending happens in the sRGB target
}
#endif

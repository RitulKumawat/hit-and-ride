// ================= after the lighting: bloom, motion blur, sharpening, film look
// only where there is no MetalFX: stretches the part of the picture that was drawn to the size of the screen
kernel void plain_up(texture2d<float> s [[texture(0)]], texture2d<float,access::write> o [[texture(1)]], constant float2&used [[buffer(0)]], uint2 g [[thread_position_in_grid]]) { o.write(s.sample(smpC,min((float2(g)+.5f)/float2(o.get_width(),o.get_height())*used,used-.5f/float2(s.get_width(),s.get_height())),level(0)),g); }
kernel void bloom_down(texture2d<float> s [[texture(0)]], texture2d<float,access::write> o [[texture(1)]], constant int&first [[buffer(0)]], uint2 g [[thread_position_in_grid]]) { float2 r=1/float2(o.get_width(),o.get_height()), uv=(float2(g)+.5)*r; float3 c=0; float W=0; const float2 k[5]={float2(0),float2(-1,-1),float2(1,-1),float2(-1,1),float2(1,1)}; for(int i=0;i<5;i++){ float3 x=s.sample(smpC,uv+k[i]*r*.75).rgb; float w=(i?1.f:2.f); if(first){ x=min(x,60.f); w/=1+max3(x.r,x.g,x.b)*.25f; } c+=x*w; W+=w; } o.write(float4(c/W,1),g); }
kernel void bloom_up(texture2d<float> s [[texture(0)]], texture2d<float> cur [[texture(1)]], texture2d<float,access::write> o [[texture(2)]], uint2 g [[thread_position_in_grid]]) { float2 r=1/float2(o.get_width(),o.get_height()), uv=(float2(g)+.5)*r; float3 c=0; for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++) c+=s.sample(smpC,uv+float2(x,y)*r*1.6).rgb*(2-abs(x))*(2-abs(y))/16.f; o.write(float4(cur.read(g).rgb*.45f+c*.62f,1),g); }
// the camera's light meter: how bright the whole picture is, judged like an eye does. st.x = the aperture now, st.y = the measured brightness
kernel void meter(texture2d<float> s [[texture(0)]], device float4&st [[buffer(0)]], constant float4&k [[buffer(1)]]) {          // k = the usual brightness of this road, how strongly to react, seconds passed (below 0 = a new shot)
    float sum=0,W=0; const uint w=s.get_width(),h=s.get_height(); for(uint y=0;y<h;y++) for(uint x=0;x<w;x++){ float2 q=(float2(x,y)+.5f)/float2(w,h)-.5f; float g=1-1.2f*dot(q,q); sum+=g*log2(max(lum(s.read(uint2(x,y)).rgb),1e-4f)); W+=g; }
    float L=exp2(sum/W), want=clamp(pow(k.x/L,k.y),.28f,1.45f); st=float4(k.z<0?want:mix(st.x,want,1-exp(-k.z*(want<st.x?2.6f:1.5f))),L,want,0); }
static float3 aces(float3 c){ const float3x3 A=float3x3(float3(.59719,.07600,.02840),float3(.35458,.90834,.13383),float3(.04823,.01566,.83777)), B=float3x3(float3(1.60475,-.10208,-.00327),float3(-.53108,1.10813,-.07276),float3(-.07367,-.00605,1.07602)); c=A*c; c=(c*(c+.0245786f)-.000090537f)/(c*(.983729f*c+.4329510f)+.238081f); return saturate(B*c); }
// film turns every bright colour into white. Half of the time we keep the colour: sunsets stay orange, neon stays neon
static float3 film(float3 c){ const float p=max3(c.r,c.g,c.b)+1e-4f, q=aces(float3(p)).g; float3 keep=c/p*q; keep=mix(keep,float3(q),.85f*smoothstep(2.2f,16.f,p)); return mix(aces(c),keep,.5f); }
static float3 squash(float3 x){ return x/(1+max3(x.r,x.g,x.b)); }
fragment float4 post_fs(FS v [[stage_in]], constant Frame&f [[buffer(0)]], texture2d<float> C [[texture(0)]], texture2d<float> M [[texture(1)]], texture2d<float> Bl [[texture(2)]], texture2d<float> Bl3 [[texture(3)]], constant float4&eye [[buffer(1)]]) {
    if(f.art.x==1) return float4(saturate(C.sample(smpC,v.uv).rgb),1);
    float2 uv=v.uv, sz=f.res.xy, ir=f.inres.xy-1; auto Mv=[&](float2 q){ return M.read(uint2(saturate(q)*ir)).xy; }; float nz=ign(v.pos.xy,f.jitter.z); float2 vel=Mv(uv)*.16f; float len=length(vel*sz), cap=sz.y*.014f; if(len>cap) vel*=cap/len; len=min(len,cap);
    float3 c=C.sample(smpC,uv).rgb; float W=1, k1=sz.y/1080; if(len>.8f*k1){ int n=int(clamp(len/k1*.5f,6.f,16.f)); for(int i=0;i<n;i++){ float t=(i+.25f+.5f*nz)/n-.5f; float2 q=uv+vel*t; float w=saturate(length(Mv(q)*sz)*.16f/len*1.25f-.12f); c+=C.sample(smpC,q).rgb*w; W+=w; } } c/=W;
    { float2 px=1/sz; float3 A=squash(C.sample(smpC,uv+float2(0,-px.y)).rgb),B=squash(C.sample(smpC,uv+float2(0,px.y)).rgb),L=squash(C.sample(smpC,uv+float2(-px.x,0)).rgb),Q=squash(C.sample(smpC,uv+float2(px.x,0)).rgb),E=squash(c), mn=min(min(min(A,B),min(L,Q)),E), mx=max(max(max(A,B),max(L,Q)),E), amt=sqrt(saturate(min(mn,1-mx)/max(mx,1e-4f))); float g=-.19f*saturate(1.2f-len*.1f/k1)*amt.g; E=saturate((E+(A+B+L+Q)*g)/(1+4*g)); c=E/max(1-max3(E.r,E.g,E.b),1e-3f); }
    c=mix(c,Bl.sample(smpC,uv).rgb,.055f); if(f.look.w>0) c=mix(c,Bl3.sample(smpC,uv).rgb,f.look.w); float2 q=uv-.5; c*=1-.55f*dot(q,q)*1.25f; c=film(c*f.look.z*eye.x); { float l=lum(c); c=mix(float3(l),c,1.10f); c*=mix(float3(1.0f,.99f,.985f),float3(1.02f,1.0f,.965f),smoothstep(.02f,.45f,l)); c=mix(c,c*c*(3-2*c),.22f); }
    float gr=h01(int(v.pos.x)+int(f.jitter.z)*37,int(v.pos.y)+int(f.jitter.z)*91)-.5f; c=sqrt(c); c=max(c+gr*.012f,0.f); return float4(c*c,1);
}

// ================= menus and dials: rounded boxes, letters, pictures
struct UO { float4 pos [[position]]; float2 uv, q; float4 col, box, kind; };
vertex UO ui_vs(uint id [[vertex_id]], const device UIV*V [[buffer(0)]], constant float2&size [[buffer(1)]]) { UIV v=V[id]; return {float4(v.pos.x/size.x*2-1,1-v.pos.y/size.y*2,0,1),v.uv,v.uv,v.col,v.box,v.kind}; }
fragment float4 ui_fs(UO v [[stage_in]], texture2d<float> Font [[texture(0)]], texture2d_array<float> Pic [[texture(1)]], texture2d<float> Art [[texture(2)]]) {
    float4 c=v.col; float a=c.a; if(v.kind.x>2.5f){ float4 t=Art.sample(smpC,v.uv,bias(-.6f)); return float4((c.rgb*t.r*(1-t.g)+v.box.rgb*t.g)*t.b*a,max(t.r,t.g)*a); }          // the painted name
    if(v.kind.x>.5f&&v.kind.x<1.5f) a*=Font.sample(smpC,v.uv,level(0)).r;
    else { float2 b=v.box.xy, p=v.kind.x>1.5f?(v.q-.5f)*2*b:v.q; if(v.kind.x>1.5f){ float4 t=Pic.sample(smpC,float2(v.kind.z+v.uv.x*(v.kind.w-v.kind.z),v.box.w>0?.5f+(v.uv.y-.5f)*v.box.w:v.uv.y),uint(v.kind.y)); if(v.kind.y>7.5f){ c.rgb*=t.rgb; a*=t.a; } else c.rgb*=t.rgb*(1-.88f*smoothstep(.52f,.90f,v.uv.y)); }          // darker at the bottom, where the name stands
        float2 d=fabs(p)-b+v.box.z; float s=length(max(d,0.f))+min(max(d.x,d.y),0.f)-v.box.z, w=max(fwidth(s),1e-4f); if(v.box.w>0&&v.kind.x<.5f&&v.kind.y>0) a*=saturate(.5f-s/w)*saturate(.5f+(s+v.kind.y)/w); else a*=v.box.w>0&&v.kind.x<.5f?smoothstep(0.f,-v.box.w,s):saturate(.5f-s/w); }
    return float4(c.rgb*a,a);                    // colours arrive linear; blending happens in the sRGB target
}

// ================================================================ the upscaler (on a Mac this is Apple's MetalFX)
// The world is drawn smaller than the window, and every frame it is shifted by a part of a dot. This puts the frames of the last moments together into one sharp, calm picture.
#ifdef E_upscale
layout(buffer_reference,scalar,buffer_reference_align=16) restrict readonly buffer C1_ { float4 upIn_; float4 upOut_; float4 upJit_; };
// K: how far away the thing in this dot is, how many good looks it has had
// width, height, 1/width, 1/height of the small picture and of the big one; the shift, z = start afresh
// very bright dots count less, or a single one would sparkle for a long time
float3 squeeze(float3 c){ return c/(1+max3(c.r,c.g,c.b)); }
float3 unsqueeze(float3 c){ return c/max(1-max3(c.r,c.g,c.b),1/2048.f); }
float3 toY(float3 c){ return float3(dot(c,float3(.25f,.5f,.25f)),dot(c,float3(.5f,0,-.5f)),dot(c,float3(-.25f,.5f,-.25f))); }
float3 fromY(float3 c){ return float3(c.x+c.y-c.z,c.x+c.z,c.x-c.y-c.z); }
float3 before(float2 uv){          // the last picture, read with a sharp filter (Catmull-Rom in five looks) that never goes beyond the dots it has read
    float2 p=uv*C1_(SB(1)).upOut_.xy, c=floor(p-.5f)+.5f, f=p-c, w0=f*(-.5f+f*(1-.5f*f)), w1=1+f*f*(-2.5f+1.5f*f), w2=f*(.5f+f*(2-1.5f*f)), w3=f*f*(-.5f+.5f*f), w12=w1+w2, t0=(c-1)*C1_(SB(1)).upOut_.zw, t3=(c+2)*C1_(SB(1)).upOut_.zw, t12=(c+w2/w12)*C1_(SB(1)).upOut_.zw;
    const float a=w12.x*w0.y, b=w0.x*w12.y, m=w12.x*w12.y, d=w3.x*w12.y, e=w12.x*w3.y; const float3 A=squeeze(textureLod(sampler2D(TEX(3),smpC),float2(t12.x,t0.y),0).rgb), B=squeeze(textureLod(sampler2D(TEX(3),smpC),float2(t0.x,t12.y),0).rgb), M=squeeze(textureLod(sampler2D(TEX(3),smpC),t12,0).rgb), D=squeeze(textureLod(sampler2D(TEX(3),smpC),float2(t3.x,t12.y),0).rgb), E=squeeze(textureLod(sampler2D(TEX(3),smpC),float2(t12.x,t3.y),0).rgb);
    return clamp((A*a+B*b+M*m+D*d+E*e)/(a+b+m+d+e),min(M,min(min(A,B),min(D,E))),max(M,max(max(A,B),max(D,E)))); }
void upscale(uint3 id){
    if(any(greaterThanEqual(id.xy,uint2(C1_(SB(1)).upOut_.xy)))) return; const float2 uv=(id.xy+.5f)*C1_(SB(1)).upOut_.zw, at=uv*C1_(SB(1)).upIn_.xy+C1_(SB(1)).upJit_.xy; const int2 c=int2(floor(at)), hi=int2(C1_(SB(1)).upIn_.xy)-1; const float ratio=C1_(SB(1)).upOut_.x*C1_(SB(1)).upIn_.z;
    // the nine nearest dots of the small picture: their mean by distance, their range, and the nearest thing among them
    float3 sum=float3(0), m1=float3(0), m2=float3(0), lo=float3(1e9f), up=float3(-1e9f); float W=0, G=0, best=-1, trust=0, mine=0; int2 bp=c; for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){ const int2 q=clamp(c+int2(x,y),int2(0),hi); const float3 k=toY(squeeze(max(texelFetch(TEX(0),ivec2(q),0).rgb,0))); const float2 d=(float2(c+int2(x,y))+.5f-at); const float r=dot(d,d), w=exp(-2.1f*r); sum+=k*w; W+=w; trust=max(trust,exp(-1.15f*r*ratio*ratio)); const float g=exp(-.55f*r); m1+=k*g; m2+=k*k*g; G+=g; lo=min(lo,k); up=max(up,k); const float z=texelFetch(TEX(1),ivec2(q),0).r; if(x==0&&y==0) mine=z; if(z>best){ best=z; bp=q; } }
    const float3 now=sum/W; m1/=G; const float3 dev=sqrt(max(m2/G-m1*m1,0)); const float far=.1f/max(mine,1e-5f), near_=.1f/max(best,1e-5f); const float2 v=texelFetch(TEX(2),ivec2(bp),0).xy, was=uv-v;
    // where something much nearer stood a moment ago, the past knows nothing about this dot
    const float4 od=textureGather(sampler2D(TEX(5),smpC),was,0); const float stood=min(min(od.x,od.y),min(od.z,od.w)); const bool lost=C1_(SB(1)).upJit_.z>0||anyBelow(was,0)||anyAbove(was,1)||stood<near_*.80f-.35f; float n=0; float3 o=now; const float w=max(trust,.06f);
    if(!lost){ const float pix=length(v*C1_(SB(1)).upOut_.xy); n=textureLod(sampler2D(TEX(5),smpC),was,0).y;
        // what the past says must be possible today: near the colours round this dot. A still picture may keep finer things than today's few dots can show
        const float3 old=toY(before(was)), wide=dev*mix(1.75f,1.05f,saturate(pix*.25f))+.0012f, a=max(m1-wide,lo), b=max(min(m1+wide,up),a), mid=(a+b)*.5f, hf=max((b-a)*.5f,1e-4f); const float3 off=old-mid; const float out_=max3(abs(off.x)/hf.x,abs(off.y)/hf.y,abs(off.z)/hf.z); const float3 kept=out_>1?mid+off/out_:old; if(out_>1) n*=mix(1,.25f,saturate((out_-1)*.7f)); n=min(n,mix(15,9,saturate(pix/24))); o=mix(kept,now,saturate(w/(n+w))); }
    imageStore(IMG(4),int2(id.xy),float4(unsqueeze(max(fromY(o),0)),1)); imageStore(IMG(6),int2(id.xy),float4(min(far,6e4f),min(n+w,16),0,0)); }
layout(local_size_x=8,local_size_y=8) in;
void main(){ upscale(gl_GlobalInvocationID); }
#endif

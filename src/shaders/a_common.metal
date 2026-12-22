constexpr sampler smpR(filter::linear,mip_filter::linear,address::repeat,max_anisotropy(12));
constexpr sampler smpG(filter::linear,mip_filter::linear,address::repeat,max_anisotropy(6));
constexpr sampler smpT(filter::linear,mip_filter::linear,address::clamp_to_edge,max_anisotropy(6));
constexpr sampler smpC(filter::linear,mip_filter::linear,address::clamp_to_edge);
constexpr sampler smpSky(filter::linear,mip_filter::linear,s_address::repeat,t_address::clamp_to_edge);
constexpr sampler smpSh(filter::linear,address::clamp_to_edge,compare_func::greater_equal);
#define PI 3.14159265f
constant bool LEAFY [[function_constant(0)]];          // things with holes in their picture (leaves, signs) are drawn separately: solid things are much cheaper

// what every surface writes down before any light is worked out
struct GB { float4 albedo [[color(0)]]; float4 normal [[color(1)]]; float4 mat [[color(2)]]; float2 vel [[color(3)]]; };   // colour + occlusion; normal + roughness; metal, coat, see-through, type (.5 water, 1 lamp)
struct VO { float4 pos [[position]]; float3 w, pw, n, b; float2 uv; float4 col, mr; };
struct TO { float4 pos [[position]]; float3 w; };
struct ShO { float4 pos [[position]]; float2 uv; };
struct FS { float4 pos [[position]]; float2 uv; };

static float2 motion(float3 w,float3 pw,constant Frame&f){ float4 a=f.viewProjNJ*float4(w,1), b=f.prevViewProjNJ*float4(pw,1); return (a.xy/a.w-b.xy/b.w)*float2(.5,-.5); }   // how far this point moved since the last frame
static float ign(float2 p,float n){ return fract(52.9829189f*fract(dot(p+5.588238f*fmod(n,64.f),float2(.06711056f,.00583715f)))); }
static float2 dirUV(float3 d,float rot){ return float2(fract((atan2(d.x,d.z)+rot)/(2*PI)+.5f),acos(clamp(d.y,-1.f,1.f))/PI); }
static float3 uvDir(float2 uv){ float p=(uv.x-.5f)*2*PI,t=uv.y*PI; return float3(sin(p)*sin(t),cos(t),cos(p)*sin(t)); }
static float2 mapUV(float2 xz,constant Frame&f){ return (xz-f.map.xy)*f.map.z; }
static float landH(texture2d<float> H,float2 xz,constant Frame&f,float lod){ return H.sample(smpC,mapUV(xz,f),level(lod)).r*H_RANGE+H_MIN; }
static float3 landN(texture2d<float> Nm,float2 uv){ float2 n=Nm.sample(smpT,uv).xy; return float3(n.x,sqrt(max(.03f,1-dot(n,n))),n.y); }
static float lum(float3 c){ return dot(c,float3(.2126f,.7152f,.0722f)); }
vertex FS full_vs(uint id [[vertex_id]]) { float2 q=float2((id<<1)&2,id&2); return {float4(q*float2(2,-2)+float2(-1,1),0,1),q}; }

// ================= light from the sky, worked out once from the sky photo
kernel void env_base(texture2d<float> sky [[texture(0)]], texture2d<float,access::write> o [[texture(1)]], constant float4&gr [[buffer(0)]], constant float4&glow [[buffer(1)]], uint2 g [[thread_position_in_grid]]) {
    float2 uv=(float2(g)+.5)/float2(o.get_width(),o.get_height()); float3 d=uvDir(uv);
    o.write(float4(mix(gr.rgb,min(sky.sample(smpSky,float2(uv.x,uv.y/SKYCUT),level(3)).rgb*gr.w,9.f)+glow.rgb*exp(-max(d.y,0.f)*4.5f),smoothstep(-.03f,.03f,d.y)),1),g);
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
// how high above the ground the shadow of the hills reaches, for the whole map
kernel void hill_shadow(texture2d<float> H [[texture(0)]], texture2d<float,access::write> o [[texture(1)]], constant float4&L [[buffer(0)]], constant float4&map [[buffer(1)]], uint2 g [[thread_position_in_grid]]) {
    float2 uv=(float2(g)+.5)/o.get_width(), d=normalize(L.xz); float tn=L.y/length(L.xz), top=-1e3, st=3;
    for(float t=4;t*tn<H_RANGE&&t<6000;t+=st,st*=1.045f){ float2 q=uv+d*t*map.z; if(any(q<0)||any(q>1)) break; top=max(top,H.sample(smpC,q,level(clamp(log2(st/2),0.f,5.f))).r*H_RANGE+H_MIN-t*tn); }
    o.write(top,g);
}

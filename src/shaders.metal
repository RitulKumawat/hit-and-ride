struct V { float4 pos [[position]]; float3 w, n; float4 c; };
vertex V box_vs(uint id [[vertex_id]], constant Frame&f [[buffer(0)]], constant Draw&d [[buffer(1)]]) {
    uint face=id/6, k=id%6; float2 q=float2((0x32>>k)&1,(0x2C>>k)&1)*2-1;   // two triangles per face
    float s=face&1?1:-1; uint a=face/2; float3 p; p[a]=s; p[(a+1)%3]=q.x*s; p[(a+2)%3]=q.y;
    float3 n=0; n[a]=s; float4 w=d.model*float4(p*0.5,1);
    return {f.viewProj*w,w.xyz,normalize((d.model*float4(n,0)).xyz),d.color};
}
vertex V ground_vs(uint id [[vertex_id]], constant Frame&f [[buffer(0)]]) {
    float2 q=float2((0x32>>id)&1,(0x2C>>id)&1)*2-1; float3 w=float3(f.eye.x+q.x*3000,0,f.eye.z+q.y*3000);
    return {f.viewProj*float4(w,1),w,float3(0,1,0),float4(0,0,0,0)};
}
fragment float4 basic_fs(V v [[stage_in]], constant Frame&f [[buffer(0)]]) {
    float3 c=v.c.rgb;
    if(v.c.a==0){ float d=(v.w.x-road_x(v.w.z))*cos(atan(road_dx(v.w.z)));
        c = fabs(d)<5 ? float3(.22) : float3(.36,.42,.30);
        if(fabs(d)<.08 && fract(v.w.z/9)<.45) c=.9; }
    float l=.35+.65*saturate(dot(normalize(v.n),f.sun.xyz));
    float fog=1-exp(-distance(v.w,f.eye.xyz)*.0012);
    return float4(mix(c*l,float3(.70,.76,.82),fog),1);
}

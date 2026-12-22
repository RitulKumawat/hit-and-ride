// Puts the rider on the bike with maths instead of recorded animation:
// hands are pulled to the grips, feet to the pegs, elbows and knees follow.
// Works in the rider model's own space: centimetres, +y up, +z forward, +x the rider's left.
#pragma once
#include "assets.h"
#include "math.h"
struct Seat { float3 grip={32.5f,110.5f,21.5f}, hip={0,93.5f,-33}, peg={23.5f,40.5f,-33}; float fwd=.44f; };      // where hands, hips and feet go, and how far the back leans (radians)
struct RiderPose { float lean=0, steer=0, tuck=0, brake=0, t=0, speed=0; };
struct Rider {
    Skin s; int hips,sp0,sp1,sp2,neck,head,arm[2],fore[2],hand[2],mid[2],leg[2],shin[2],foot[2],toe[2]; std::vector<int> finger;   // finger joint number 1..3, 0 = not a finger
    typedef simd_quatf Q;
    void init(const Skin&k){ s=k; hips=s.find("Hips"); sp0=s.find("Spine_"); sp1=s.find("Spine1"); sp2=s.find("Spine2"); neck=s.find("Neck"); head=s.find("Head_");
        const char*sd[2]={"Left","Right"}; for(int i=0;i<2;i++){ std::string n=sd[i]; arm[i]=s.find((n+"Arm").c_str()); fore[i]=s.find((n+"ForeArm").c_str()); hand[i]=s.find((n+"Hand_").c_str()); mid[i]=s.find((n+"HandMiddle1").c_str()); leg[i]=s.find((n+"UpLeg").c_str()); shin[i]=s.find((n+"Leg_").c_str()); foot[i]=s.find((n+"Foot").c_str()); toe[i]=s.find((n+"ToeBase").c_str()); }
        finger.assign(s.name.size(),0); for(size_t i=0;i<s.name.size();i++) for(auto f:{"Index","Middle","Ring","Pinky"}){ auto p=s.name[i].find(f); if(p!=std::string::npos) finger[i]=std::min(4,s.name[i][p+strlen(f)]-'0'); } }
    static Q frame(float3 d0,float3 u0,float3 d1,float3 u1){ auto B=[](float3 d,float3 u){ d=normalize(d); float3 r=normalize(cross(u,d)); return simd_matrix(d,cross(d,r),r); }; return simd_quaternion(matrix_multiply(B(d1,u1),simd_transpose(B(d0,u0)))); }
    static Q ax(float a,float x,float y,float z){ return simd_quaternion(a,v3(x,y,z)); }
    void solve(const RiderPose&p,const Seat&st,float4x4*out)const{
        size_t n=s.name.size(); std::vector<Q> R(n,simd_quaternion(0.f,v3(1,0,0))); std::vector<float3> P=s.bind; auto&b=s.bind; float breathe=sinf(p.t*1.9f)*.008f, buzz=sinf(p.t*31)*.0015f*std::min(1.f,p.speed/20);
        float t=p.tuck; const float L=std::clamp(p.lean/.85f,-1.f,1.f), Lh=L*fabsf(L)*.35f+L*.65f; Q hipR=simd_mul(ax(Lh*.15f,0,0,1),simd_mul(ax(-Lh*.16f,0,1,0),ax(st.fwd+.30f*t-p.brake*.10f,1,0,0))), foreR[2],handR[2],shinR[2]; float3 ik[2],ikl[2];
        for(size_t j=0;j<n;j++){ int q=s.parent[j]; if(q>=0){ R[j]=R[q]; P[j]=P[q]+simd_act(R[q],b[j]-b[q]); }
            if((int)j==hips){ P[j]=v3(Lh*-12,st.hip.y-2*t-3.5f*fabsf(Lh),st.hip.z+3*t-p.brake*2); R[j]=hipR; }
            if((int)j==sp0||(int)j==sp1||(int)j==sp2) R[j]=simd_mul(R[j],simd_mul(ax(Lh*.050f,0,0,1),ax(.095f+.065f*t+breathe+buzz,1,0,0)));
            if((int)j==neck) R[j]=simd_mul(R[j],ax(-.22f-.18f*t,1,0,0));
            if((int)j==head){ Q level=simd_mul(ax(-p.lean*.22f,0,0,1),simd_mul(ax(-Lh*.42f-p.steer*.10f,0,1,0),ax(.04f+.12f*t+buzz*2,1,0,0))); R[j]=level; }
            for(int i=0;i<2;i++){ float x=i?-1:1;
                if((int)j==arm[i]){ float3 grip=v3(x*st.grip.x,st.grip.y,st.grip.z+x*p.steer*4), w=grip+v3(x*1.0f,3.4f,-6.0f), S=P[j]; float a=length(b[fore[i]]-b[arm[i]]), c=length(b[hand[i]]-b[fore[i]]); float3 e=ikBend(S,w,a,c,v3(x*.62f,-.80f+.1f*t,-.30f)); float3 nrm=normalize(cross(e-S,w-e)); float sg=i?1:-1; R[j]=frame(b[fore[i]]-b[arm[i]],v3(0,1,0),e-S,nrm*sg); foreR[i]=frame(b[hand[i]]-b[fore[i]],v3(0,1,0),w-e,nrm*sg*.45f+v3(0,1,0)*.55f); handR[i]=frame(b[mid[i]]-b[hand[i]],v3(0,1,0),v3(-x*.10f,-.42f,1),v3(0,1,.3f)); ik[i]=w; }
                if((int)j==fore[i]) R[j]=foreR[i]; if((int)j==hand[i]) R[j]=handR[i];
                if((int)j==leg[i]){ float open=std::max(0.f,-p.lean*x)*24; float3 f=v3(x*st.peg.x,st.peg.y,st.peg.z), S=P[j]; float a=length(b[shin[i]]-b[leg[i]]), c=length(b[foot[i]]-b[shin[i]]); float3 k=ikBend(S,f,a,c,v3(x*(.30f+open*.05f),.35f,1)); float3 nrm=normalize(cross(k-S,f-k)); R[j]=frame(b[shin[i]]-b[leg[i]],v3(1,0,0),k-S,nrm); shinR[i]=frame(b[foot[i]]-b[shin[i]],v3(1,0,0),f-k,nrm); ikl[i]=f; }
                if((int)j==shin[i]) R[j]=shinR[i]; if((int)j==foot[i]) R[j]=frame(b[toe[i]]-b[foot[i]],v3(0,1,0),v3(x*.16f,-.42f,1),v3(0,1,.3f)); if((int)j==toe[i]) R[j]=frame(v3(0,0,1),v3(0,1,0),v3(x*.16f,-.05f,1),v3(0,1,0)); }
            if(finger[j]&&finger[j]<4){ bool L=s.name[j].find("Left")!=std::string::npos; R[j]=simd_mul(R[j],ax(finger[j]==1?.75f:1.05f,0,0,L?-1:1)); }
        }
        for(size_t j=0;j<n;j++){ float4x4 M=simd_matrix4x4(R[j]); M.columns[3]=make_float4(P[j]-simd_act(R[j],b[j]),1); out[j]=M; }
    }
    static float3 ikBend(float3 S,float3 T,float a,float c,float3 pole){ float3 d=T-S; float L=length(d), m=(a+c)*.999f; if(L>m){ d*=m/L; L=m; } float3 u=d/L; float k=(a*a+L*L-c*c)/(2*L), h=sqrtf(std::max(0.f,a*a-k*k)); float3 p=normalize(pole-u*dot(pole,u)); return S+u*k+p*h; }
};

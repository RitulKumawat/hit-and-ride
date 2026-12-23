// Puts the rider on the bike with maths instead of recorded animation:
// hands are pulled to the grips, feet to the pegs, elbows and knees follow.
// Works in the rider model's own space: centimetres, +y up, +z forward, +x the rider's left.
#pragma once
#include "assets.h"
#include "math.h"
#include "race.h"
struct RiderPose { float lean=0, steer=0, tuck=0, brake=0, t=0, speed=0, foot=0; int act=0, side=1, tool=0; float actT=0, hurt=0; };      // act 1 = punch or swing, 2 = kick; side 1 = right; hurt = pushed to the right (+) or left (-); foot = left foot on the ground
inline float tuckOf(const Body&b){ return sstep(18,52,b.speed)*(.4f+.6f*b.throttle); }          // how low he lies on the tank
struct Held { float3 at=v3(0,0,0), dir=v3(0,1,0); };                                  // what he holds: where, and which way it points
struct Rider {
    Skin s; int hips,sp0,sp1,sp2,neck,head,arm[2],fore[2],hand[2],mid[2],leg[2],shin[2],foot[2],toe[2]; std::vector<int> finger;   // finger joint number 1..3, 0 = not a finger
    typedef simd_quatf Q;
    void init(const Skin&k){ s=k; hips=s.find("Hips"); sp0=s.find("Spine_"); sp1=s.find("Spine1"); sp2=s.find("Spine2"); neck=s.find("Neck"); head=s.find("Head_");
        const char*sd[2]={"Left","Right"}; for(int i=0;i<2;i++){ std::string n=sd[i]; arm[i]=s.find((n+"Arm").c_str()); fore[i]=s.find((n+"ForeArm").c_str()); hand[i]=s.find((n+"Hand_").c_str()); mid[i]=s.find((n+"HandMiddle1").c_str()); leg[i]=s.find((n+"UpLeg").c_str()); shin[i]=s.find((n+"Leg_").c_str()); foot[i]=s.find((n+"Foot").c_str()); toe[i]=s.find((n+"ToeBase").c_str()); }
        finger.assign(s.name.size(),0); for(size_t i=0;i<s.name.size();i++) for(auto f:{"Index","Middle","Ring","Pinky"}){ auto p=s.name[i].find(f); if(p!=std::string::npos) finger[i]=std::min(4,s.name[i][p+strlen(f)]-'0'); } }
    static Q frame(float3 d0,float3 u0,float3 d1,float3 u1){ auto B=[](float3 d,float3 u){ d=normalize(d); float3 r=normalize(cross(u,d)); return simd_matrix(d,cross(d,r),r); }; return simd_quaternion(matrix_multiply(B(d1,u1),simd_transpose(B(d0,u0)))); }
    static Q ax(float a,float x,float y,float z){ return simd_quaternion(a,v3(x,y,z)); }
    // a path through points in space, each reached at its own time, slow in and slow out
    static float3 path(const float*t,const float3*p,int n,float x){ if(x<=t[0]) return p[0]; for(int i=1;i<n;i++) if(x<t[i]){ float u=(x-t[i-1])/(t[i]-t[i-1]); u=u*u*(3-2*u); return p[i-1]+(p[i]-p[i-1])*u; } return p[n-1]; }
    void solve(const RiderPose&p,const Seat&st,float4x4*out,Held*held=nullptr)const{
        size_t n=s.name.size(); std::vector<Q> R(n,simd_quaternion(0.f,v3(1,0,0))); std::vector<float3> P=s.bind; auto&b=s.bind; float breathe=sinf(p.t*1.9f)*.008f, buzz=sinf(p.t*31)*.0015f*std::min(1.f,p.speed/20);
        float t=p.tuck; const float L=std::clamp(p.lean/.60f,-1.f,1.f), Lh=L*fabsf(L)*.35f+L*.65f; Q hipR=simd_mul(ax(Lh*.15f,0,0,1),simd_mul(ax(-Lh*.16f,0,1,0),ax(st.fwd+.30f*t-p.brake*.10f,1,0,0))), foreR[2],handR[2],shinR[2]; float3 ik[2],ikl[2];
        const int limb=p.side>0?1:0; const float xs=p.side>0?-1:1; const bool swing=p.act==1&&p.tool; const float len=swing?.62f:p.act==2?.62f:.50f, env=p.act?sinf(3.1416f*std::pow(std::clamp(p.actT/len,0.f,1.f),.62f)):0;      // xs = his left is +x
        const float roll=p.side*env*(p.act==1?.20f:-.26f)+p.hurt*.34f, twist=p.act==1?-p.side*(p.actT<.12f?-.35f*env:.55f*env):0; Q sway=simd_mul(ax(roll*.33f,0,0,1),ax(twist*.33f,0,1,0)); Held H; H.at=v3(xs*34,112,20);
        for(size_t j=0;j<n;j++){ int q=s.parent[j]; if(q>=0){ R[j]=R[q]; P[j]=P[q]+simd_act(R[q],b[j]-b[q]); }
            if((int)j==hips){ P[j]=v3(Lh*-12,st.hip.y-2*t-3.5f*fabsf(Lh),st.hip.z+3*t-p.brake*2); R[j]=hipR; }
            if((int)j==sp0||(int)j==sp1||(int)j==sp2) R[j]=simd_mul(R[j],simd_mul(ax(Lh*.050f,0,0,1),ax(.095f+.065f*t+breathe+buzz,1,0,0))), R[j]=simd_mul(sway,R[j]);
            if((int)j==neck) R[j]=simd_mul(R[j],ax(-.22f-.18f*t,1,0,0));
            if((int)j==head){ Q level=simd_mul(ax(p.hurt*.30f,0,0,1),simd_mul(ax(p.act?-p.side*env*.45f:0,0,1,0),simd_mul(ax(-p.lean*.22f,0,0,1),simd_mul(ax(-Lh*.42f-p.steer*.10f,0,1,0),ax(.04f+.12f*t+buzz*2,1,0,0))))); R[j]=level; }
            for(int i=0;i<2;i++){ float x=i?-1:1;
                if((int)j==arm[i]){ float3 grip=v3(x*st.grip.x,st.grip.y,st.grip.z+x*p.steer*4), w=grip+v3(x*1.0f,3.4f,-6.0f), S=P[j], pole=v3(x*.62f,-.80f+.1f*t,-.30f); const bool hits=i==limb&&p.act==1; if(hits){ const float tf[5]={0,.09f,.17f,.25f,.50f}, ts[5]={0,.13f,.24f,.34f,.62f}; const float3 pf[5]={w,v3(xs*37,127,-18),v3(xs*78,134,4),v3(xs*72,128,10),w}, ps[5]={w,v3(xs*36,164,-26),v3(xs*76,124,20),v3(xs*46,90,36),w}; w=path(swing?ts:tf,swing?ps:pf,5,p.actT); pole=v3(x*.5f,-.25f,-.85f); } float a=length(b[fore[i]]-b[arm[i]]), c=length(b[hand[i]]-b[fore[i]]); float3 e=ikBend(S,w,a,c,pole); float3 nrm=normalize(cross(e-S,w-e)); float sg=i?1:-1; R[j]=frame(b[fore[i]]-b[arm[i]],v3(0,1,0),e-S,nrm*sg); foreR[i]=frame(b[hand[i]]-b[fore[i]],v3(0,1,0),w-e,nrm*sg*.45f+v3(0,1,0)*.55f); handR[i]=hits?frame(b[mid[i]]-b[hand[i]],v3(0,1,0),w-e,v3(0,1,.2f)):frame(b[mid[i]]-b[hand[i]],v3(0,1,0),v3(-x*.10f,-.42f,1),v3(0,1,.3f)); ik[i]=w; if(i==limb) H.at=w+(hits?normalize(w-e)*7.f:v3(0,-3.f,7)); }
                if((int)j==fore[i]) R[j]=foreR[i]; if((int)j==hand[i]) R[j]=handR[i];
                if((int)j==leg[i]){ float open=std::max(0.f,-p.lean*x)*24; float3 f=v3(x*(st.peg.x+.8f),st.peg.y+1.3f,st.peg.z), S=P[j]; if(!i&&p.foot>0) f=f+(v3(35,11.5f,st.hip.z+17)-f)*p.foot+v3(5,7,0)*sinf(3.1416f*p.foot); if(i==limb&&p.act==2){ const float tk[5]={0,.10f,.21f,.31f,.62f}; const float3 pk[5]={f,v3(xs*30,68,-6),v3(xs*98,72,-10),v3(xs*86,68,-12),f}; f=path(tk,pk,5,p.actT); } float a=length(b[shin[i]]-b[leg[i]]), c=length(b[foot[i]]-b[shin[i]]); float3 k=ikBend(S,f,a,c,v3(x*(.30f+open*.05f),.35f,1)); float3 nrm=normalize(cross(k-S,f-k)); R[j]=frame(b[shin[i]]-b[leg[i]],v3(1,0,0),k-S,nrm); shinR[i]=frame(b[foot[i]]-b[shin[i]],v3(1,0,0),f-k,nrm); ikl[i]=f; }
                if((int)j==shin[i]) R[j]=shinR[i]; if((int)j==foot[i]) R[j]=frame(b[toe[i]]-b[foot[i]],v3(0,1,0),v3(x*.16f,i?st.toe:lerpf(st.toe,-.46f,p.foot),1),v3(0,1,-st.toe*.7f)); if((int)j==toe[i]) R[j]=frame(v3(0,0,1),v3(0,1,0),v3(x*.16f,(i?st.toe:lerpf(st.toe,-.40f,p.foot))+.37f,1),v3(0,1,-st.toe*.4f)); }
            if(finger[j]&&finger[j]<4){ bool L=s.name[j].find("Left")!=std::string::npos; R[j]=simd_mul(R[j],ax(finger[j]==1?.75f:1.05f,0,0,L?-1:1)); }
        }
        for(size_t j=0;j<n;j++){ float4x4 M=simd_matrix4x4(R[j]); M.columns[3]=make_float4(P[j]-simd_act(R[j],b[j]),1); out[j]=M; }
        if(held){ const float ts[5]={0,.13f,.24f,.34f,.62f}; const float3 rest=p.tool==2?v3(xs*.16f,-.97f,-.14f):v3(xs*.42f,.86f,-.30f), d[5]={rest,v3(xs*.10f,.45f,-.88f),v3(xs*.93f,.10f,.36f),v3(xs*.35f,-.62f,.70f),rest}; H.dir=normalize(swing?path(ts,d,5,p.actT):rest); *held=H; }
    }
    // a body given only as fifteen joints (rider space, centimetres): used while he falls, runs and climbs back on
    void fromPoints(const float3*J,float4x4*out,const float3*sole=nullptr)const{          // sole = where the two feet point
        size_t n=s.name.size(); std::vector<Q> R(n,simd_quaternion(0.f,v3(1,0,0))); std::vector<float3> P=s.bind; auto&b=s.bind; const float3 up=normalize(J[1]-J[0]), hl=normalize(J[9]-J[10]), sl=normalize(J[3]-J[4]), Y=v3(0,1,0), X=v3(1,0,0);
        Q hipR=frame(Y,X,up,hl), chest=frame(Y,X,up,sl), headR=frame(Y,X,normalize(normalize(J[2]-J[1])+up*.35f),sl);
        for(size_t j=0;j<n;j++){ int q=s.parent[j]; if(q>=0){ R[j]=R[q]; P[j]=P[q]+simd_act(R[q],b[j]-b[q]); } const int k=int(j); if(k==hips){ P[j]=J[0]; R[j]=hipR; } if(k==sp0) R[j]=simd_slerp(hipR,chest,.33f); if(k==sp1) R[j]=simd_slerp(hipR,chest,.66f); if(k==sp2) R[j]=chest; if(k==neck) R[j]=simd_slerp(chest,headR,.5f); if(k==head) R[j]=headR;
            for(int i=0;i<2;i++){ float sg=i?1:-1; float3 S=J[3+i],E=J[5+i],W=J[7+i],H=J[9+i],K=J[11+i],A=J[13+i];
                if(k==arm[i]||k==fore[i]){ float3 m=cross(E-S,W-E)*sg; if(length(m)<40) m=simd_act(chest,v3(0,0,1))*20.f+m; R[j]=k==arm[i]?frame(b[fore[i]]-b[arm[i]],Y,E-S,m):frame(b[hand[i]]-b[fore[i]],Y,W-E,m); }
                if(k==leg[i]||k==shin[i]){ float3 m=cross(K-H,A-K); if(dot(m,hl)<0) m=-m; m=normalize(m+hl*60.f); R[j]=k==leg[i]?frame(b[shin[i]]-b[leg[i]],X,K-H,m):frame(b[foot[i]]-b[shin[i]],X,A-K,m); }
                if(sole&&(k==foot[i]||k==toe[i])){ const float3 d=normalize(sole[i]); float3 u=K-A; u=normalize(u-d*dot(u,d)); if(k==foot[i]) R[j]=frame(b[toe[i]]-b[foot[i]],Y,d*.908f-u*.418f,u*.908f+d*.418f); else { float3 e=d; if(d.y<0&&d.y>-.93f) e=normalize(d*.30f+normalize(v3(d.x,0,d.z))*.70f); u=normalize(u-e*dot(u,e)); R[j]=frame(v3(0,0,1),Y,e,u); } } }
            if(finger[j]&&finger[j]<4){ bool L=s.name[j].find("Left")!=std::string::npos; R[j]=simd_mul(R[j],ax(.40f,0,0,L?-1:1)); } }
        for(size_t j=0;j<n;j++){ float4x4 M=simd_matrix4x4(R[j]); M.columns[3]=make_float4(P[j]-simd_act(R[j],b[j]),1); out[j]=M; }
    }
    static float3 ikBend(float3 S,float3 T,float a,float c,float3 pole){ float3 d=T-S; float L=length(d), m=(a+c)*.999f; if(L>m){ d*=m/L; L=m; } float3 u=d/L; float k=(a*a+L*L-c*c)/(2*L), h=sqrtf(std::max(0.f,a*a-k*k)); float3 p=normalize(pole-u*dot(pole,u)); return S+u*k+p*h; }
};
// where his eyes are, in metres and in the bike's own space: they move with him when he ducks, leans and brakes. Without it a camera at a fixed place ends up inside his chest
inline const Rider*RIG=nullptr;          // the one skeleton, once it has been loaded
inline float3 eyesOf(const Body&b){ const Seat&seat=bikeList()[b.bike].seat; if(!RIG) return v3(0,1.40f,.16f); static thread_local std::vector<float4x4> M; M.resize(RIG->s.name.size()); RiderPose p; p.lean=b.lean; p.steer=b.steer; p.tuck=tuckOf(b); p.brake=b.brake; RIG->solve(p,seat,M.data()); const float3 h=RIG->s.bind[RIG->head]; float4 e=simd_mul(M[RIG->head],simd_make_float4(h.x,h.y+10.5f,h.z+6.f,1)); return v3(-e.x,e.y,e.z)*.01f; }

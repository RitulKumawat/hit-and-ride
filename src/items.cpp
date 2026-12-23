// Things to collect on the road: boosters, first aid, armour, and something to hit with. They lie somewhere else in every race, and whatever is taken comes back later as something new.
#include "race.h"
const PickupSpec& pickup(int kind){ static const PickupSpec L[P_KINDS]={          // name, how often, colour of its light, what is in the hand afterwards
        {"NITRO",30,v3(.04f,.30f,1.f),0}, {"TURBO",15,v3(1.f,.26f,.015f),0}, {"FIRST AID",15,v3(.05f,1.f,.20f),0}, {"ARMOUR",10,v3(.20f,.75f,1.f),0}, {"BAT",9,v3(1.f,.62f,.06f),BAT}, {"CHAIN",8,v3(1.f,.62f,.06f),CHAIN}, {"CROWBAR",8,v3(1.f,.62f,.06f),CROWBAR}, {"SLEDGEHAMMER",6,v3(1.f,.62f,.06f),HAMMER} }; return L[std::clamp(kind,0,P_KINDS-1)]; }
const char* weaponName(int w){ static const char*const N[WEAPONS]={"FIST","BAT","CHAIN","BATON","CROWBAR","SLEDGEHAMMER"}; return N[std::clamp(w,0,WEAPONS-1)]; }

int Race::anyKind(){ auto share=[&](int k){ return roam&&pickup(k).weapon?0:pickup(k).share; }; float all=0; for(int k=0;k<P_KINDS;k++) all+=share(k); float r=rnd()*all; for(int k=0;k<P_KINDS;k++) if((r-=share(k))<0) return k; return P_NITRO; }
void Race::strew(){
    item.clear(); const float H=trk->def.half; static const float LANES[5]={-.66f,-.33f,0,.33f,.66f}; for(float s=150+60*rnd();s<trk->len-70;s+=125+130*rnd()){
        if(rnd()<.28f){ const int a=anyKind(); int b_=a,c=a; while(b_==a) b_=anyKind(); while(c==a||c==b_) c=anyKind(); const int k[3]={a,b_,c}; for(int i=0;i<3;i++) item.push_back({s,(i-1)*.60f*H,0,k[i]}); }          // three side by side: take your pick
        else item.push_back({s,LANES[std::min(4,int(rnd()*5))]*H,0,anyKind()}); } }
void Race::pickups(){
    for(auto&it:item){ if(it.back>0){ it.back-=DT; if(it.back<=0){ it.back=0; it.kind=anyKind(); } continue; }
        if(b[0].state!=AWAY){ const float g=gap(it.s,b[0].s); if(g<-300&&g>-325){ it.back=1; continue; } }          // behind us they change, so the next lap is a new one
        for(int i=0;i<int(b.size());i++){ Body&k=b[i]; if(k.state!=RIDING||k.done||i==COP()) continue; const PickupSpec&P=pickup(it.kind); if(i&&(!P.weapon||k.weapon!=FIST)) continue;          // the others only bend down for a weapon
            if(fabsf(gap(it.s,k.s))>1.1f+fabsf(k.speed)*DT||fabsf(it.d-k.d)>(i?.75f:1.15f)) continue; if((it.kind==P_NITRO&&k.tanks>=TANKS)||(it.kind==P_AID&&k.hp>.96f)||(P.weapon&&k.weapon==P.weapon)) continue;          // nothing is wasted
            if(P.weapon) k.weapon=P.weapon; else if(it.kind==P_NITRO) k.tanks++; else if(it.kind==P_TURBO){ k.nitro=std::max(k.nitro,3.4f); events.push_back({BOOST,i,1}); } else if(it.kind==P_AID){ k.hp=1; k.wob=0; k.sore=0; } else k.shield=ARMOUR_T;
            it.back=14+6*rnd(); events.push_back({TAKE,i,float(it.kind)}); break; } } }

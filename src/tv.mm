#include "tv.h"
#include <algorithm>
static FILE*memory(const Tape&t){ return fmemopen(t.p,t.n,"rb"); }
static const char*vehicle(const std::string&id){ static const std::map<std::string,const char*> N={{"suv","AN SUV"},{"muscle","A MUSCLE CAR"},{"offroad","A 4X4"},{"ute","A PICKUP"},{"lifted","A PICKUP"},{"van","A VAN"},{"ambulance","AN AMBULANCE"},{"lorry","A LORRY"},{"armored","AN ARMOURED TRUCK"},{"icecream","THE ICE CREAM TRUCK"},{"motorhome","A MOTORHOME"},{"townbus","A BUS"},{"taxi","A TAXI"},{"schoolbus","A SCHOOL BUS"}}; auto i=N.find(id); return i==N.end()?"A CAR":i->second; }
// everything worth seeing in a recording
static std::vector<Moment> scan(RideReader&rd,const Track&T){
    std::vector<Moment> all; Race r; r.trk=&T; int place=0, hitCar=-99, hitRail=-99; std::string met; const auto&P=riderList();
    for(int f=0;rd.next(r);f++){ auto name=[&](int i){ return P[std::clamp(r.b[i].who,0,int(P.size())-1)].name; }; const Body&me=r.b[0]; auto add=[&](int kind,int who,int by,float worth,const std::string&t){ all.push_back({f,kind,who,by,worth,r.clock,t}); };
        for(auto&e:r.events){ if(e.kind==HIT_CAR&&e.rider==0){ hitCar=f; float best=1e9f; for(auto&c:r.car){ float d=hypotf(c.x-me.x,c.z-me.z); if(d<best){ best=d; met=vehicle(carList()[c.model].id); } } } if(e.kind==HIT_RAIL&&e.rider==0) hitRail=f;
            if(e.kind==GO) add(GO,0,-1,1.5f,"THE START"); if(e.kind==FINISH&&e.rider==0) add(FINISH,0,-1,99,me.place==1?"THE WINNER":"THE FINISH"); if(e.kind==BUSTED) add(BUSTED,0,COP(),99,"BUSTED");
            if(e.kind==FELL&&e.rider>=0&&e.rider<int(r.b.size())){ const Body&v=r.b[e.rider]; const float sp=std::max(fabsf(v.speed),hypotf(v.bvx,v.bvz)); if(e.by==0){ int w=me.weapon; add(FELL,e.rider,0,12+sp*.10f+(w?2:0),"YOU KNOCKED OFF "+name(e.rider)+(w?std::string(" WITH THE ")+weaponName(w):"")); }
                else if(e.rider==0&&e.by>0) add(FELL,0,e.by,8+sp*.12f,name(e.by)+" KNOCKED YOU OFF"); else if(e.rider==0) add(FELL,0,-1,(f-hitCar<20?9:4)+sp*.16f,f-hitCar<20?"YOU MET "+met:f-hitRail<20?"YOU AND THE BARRIER":"YOU LET GO");
                else if(fabsf(r.gap(v.s,me.s))<45) add(FELL,e.rider,e.by,4+sp*.05f,e.by>0?name(e.by)+" KNOCKED OFF "+name(e.rider):name(e.rider)+" IS DOWN"); } }
        if(place>1&&me.place==1&&r.clock>12&&me.state==RIDING) add(BACK,0,-1,5,"YOU TAKE THE LEAD"); place=me.place; }
    return all; }
void Reel::clear(){ job++; state=0; takes.clear(); k=-1; rd=nullptr; tape=nullptr; world=nullptr; }
// can a camera standing here see that point? hills and boulders are in the way, bushes are not looked at
static bool sees(const World&w,float3 e,float3 p){
    const Track&T=w.trk; const float3 d=p-e; const float L=length(d); for(float m=2;m<L-1.5f;m+=1.5f){ float3 x=e+d*(m/L); if(T.map(x.x,x.z)>x.y+.05f) return false; }
    for(auto&k:w.props.kinds) for(auto&i:k.all){ float3 q=i.posScale.xyz-e; const float r=.75f*i.posScale.w; float along=std::clamp(dot(q,d)/L,0.f,L); if(length(q-d*(along/L))<r) return false; } return true; }
void Reel::cut(std::shared_ptr<Tape> t,std::shared_ptr<World> w,int most,bool now){
    clear(); if(!t||!t->n) return; state=1; const int me=job; const Track*tk=&w->trk; auto work=^{
        RideReader r; r.riders=0; Race dummy; if(!r.open(memory(*t))||r.old){ if(job==me) state=0; return; } auto all=scan(r,*tk); std::vector<Moment> best; auto byWorth=all; std::stable_sort(byWorth.begin(),byWorth.end(),[](auto&a,auto&b){ return a.worth>b.worth; });
        for(auto&m:byWorth){ bool free=int(best.size())<most; for(auto&o:best) if(abs(o.f-m.f)<270) free=false; if(free) best.push_back(m); } std::sort(best.begin(),best.end(),[](auto&a,auto&b){ return a.f<b.f; });
        std::vector<Take> L; int hits=0; for(auto&m:best){ Take q; q.m=m; q.from=std::max(0,m.f-(m.kind==GO?70:138)); q.to=m.f+(m.kind==FINISH?120:m.kind==GO?200:150); Race a; a.trk=tk; if(!r.seek(m.f)||!r.next(a)) continue; const Body&v=a.b[m.who]; const float sp=std::max(fabsf(v.speed),hypotf(v.bvx,v.bvz)); Race z=a; for(int i=0;i<66&&r.next(z);i++); z.trk=tk; float3 end=z.focus(m.who); auto pe=tk->project(end.x,end.z,z.b[m.who].hint);
            if(m.kind==FINISH) q.cam=TV_LINE; else if(m.kind==GO) q.cam=TV_POST; else if(m.by<0) q.cam=m.text.rfind("YOU MET",0)==0&&(m.f&1)?TV_NEXT:sp>14?TV_POST:TV_FRONT; else { static const int plan[4]={TV_FRONT,TV_POST,TV_SIDE,TV_FRONT}; q.cam=plan[hits++%4]; }
            q.side=m.by>=0&&m.by<int(a.b.size())?(a.b[m.who].d>a.b[m.by].d?1.f:-1.f):q.cam==TV_NEXT?(v.d>0?-1.f:1.f):(pe.d>0?-1.f:1.f); auto stand=[&](float s,float d,float h){ float3 p=tk->at(tk->wrapS(s),d); p.y=std::max(p.y,tk->ground(p.x,p.z))+h; return p; };
            if(m.kind==FINISH) q.post=stand(13,tk->def.half-.5f,.80f); else if(m.kind==GO) q.post=stand(30,-(tk->def.half-.4f),.62f);
            else if(q.cam==TV_POST){          // ten places for the tripod: the one that sees most wins
                std::vector<float3> way; Race x; for(int o:{-75,-50,-25,0,30,60}) if(r.seek(std::max(0,m.f+o))&&r.next(x)) way.push_back(x.focus(m.who)+v3(0,.9f,0)); float best=1e9f; for(float ds:{8.5f,5.5f,12.f,16.f,22.f}) for(int o=0;o<2;o++){ float3 p=stand(pe.s+ds,((pe.d>0)!=(o>0)?-1:1)*(tk->def.half+1.0f),.80f); float bad=o*1.5f+fabsf(ds-8.5f)*.12f; for(size_t i=0;i<way.size();i++) if(!sees(*w,p,way[i])) bad+=i<2?1.5f:4; if(bad<best){ best=bad; q.post=p; } }
                for(int o=-130;o<=-50;o+=10) if(r.seek(std::max(0,m.f+o))&&r.next(x)&&!sees(*w,q.post,x.focus(m.who)+v3(0,.9f,0))) q.from=std::max(q.from,m.f+o+8); }          // starts when there is something to see
            L.push_back(q); }
        dispatch_block_t done=^{ if(job!=me) return; tape=t; world=w; trk=&w->trk; takes=L; rd=std::make_unique<RideReader>(); if(L.empty()||!rd->open(memory(*t))){ state=0; return; } state=2; }; if(now) done(); else dispatch_async(dispatch_get_main_queue(),done); };
    if(now) work(); else dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),work); }
void Reel::show(int i){ if(takes.empty()) return; k=(i%int(takes.size())+int(takes.size()))%int(takes.size()); f=takes[k].from; u=0; rd->seek(f); a.trk=b.trk=trk; rd->next(a); b=a; rd->next(b); f++; between(a,b,0,view); view.trk=trk; snap=fresh=true; }
float Reel::since() const { return k<0?0:(f-1+u-takes[k].m.f)/60.f; }           // seconds from the moment itself: before it negative
float Reel::left() const { return k<0?0:(takes[k].to-f)/60.f; }
float Reel::pace() const { if(k<0) return 1; const Take&q=takes[k]; const float t=since(); if(q.m.kind==GO||q.m.kind==BACK||q.m.kind==BUSTED) return 1; const bool line=q.m.kind==FINISH; return 1-.74f*sstep(-.26f,-.08f,t)*(1-(line?sstep(.10f,.40f,t):sstep(.62f,1.0f,t))); }
bool Reel::step(float dt,std::vector<Event>&heard){
    if(state!=2) return false; if(k<0){ show(0); return true; } u+=dt*60*pace(); while(u>=1){ u-=1; a=b; if(f>=takes[k].to||!rd->next(b)){ show(k+1); return true; } b.trk=trk; for(size_t i=0;i<b.doll.size()&&i<a.doll.size();i++) for(int j=0;j<15;j++) b.doll[i].q[j]=b.doll[i].p[j]-(b.doll[i].p[j]-a.doll[i].p[j])*.5f; f++; heard.insert(heard.end(),b.events.begin(),b.events.end()); }
    between(a,b,u,view); view.trk=trk; return false; }
Camera Reel::camera(float dt){
    const Take&q=takes[k]; const Track&T=*trk; const float t=since(); const int A=q.m.by>=0&&q.m.by<int(view.b.size())?q.m.by:q.m.who; const Body&lead=view.b[A]; const float3 pa=view.focus(A), pv=view.focus(q.m.who), mid=(pa+pv)*.5f; const float yaw=lead.yaw; float3 fd=v3(sinf(yaw),0,cosf(yaw)), rt=v3(cosf(yaw),0,-sinf(yaw)); const float h=dt*pace(); auto g=[&](float rate){ return snap?1.f:1-expf(-h*rate); }; Camera c; c.roll=0;
    float3 target=(t<0?mid:pv)+v3(0,.92f,0); float tall=2.6f, lo=8, hi=56;
    if(q.cam==TV_LINE||q.cam==TV_POST){ eye=q.post; if(q.m.kind==GO){ target=T.at(-2,0)+v3(0,1.0f,0); tall=2.8f; } if(q.cam==TV_LINE) tall=2.0f; }
    else { float3 want=q.cam==TV_SIDE?mid+rt*(q.side*5.4f)+fd*1.4f+v3(0,.80f,0):q.cam==TV_HIGH?mid-fd*22+rt*(q.side*8)+v3(0,12,0):q.cam==TV_NEXT?mid+fd*4.4f+rt*(q.side*3.7f)+v3(0,1.25f,0):mid+fd*5.6f-rt*(q.side*1.5f)+v3(0,1.10f,0); tall=q.cam==TV_HIGH?5:q.cam==TV_NEXT?2.2f:1.95f;
        if(t<.05f||snap){ vel=snap?fd*lead.speed:vel+(fd*lead.speed-vel)*g(9); eye=snap?want:eye+vel*h; eye+=(want-eye)*g(5); } else { vel*=expf(-h*2.3f); eye+=vel*h; } auto p=T.project(eye.x,eye.z,lead.hint); const float lim=T.def.half+1.3f; if(q.cam!=TV_HIGH&&fabsf(p.d)>lim){ float3 e=T.at(p.s,p.d>0?lim:-lim); eye.x=e.x; eye.z=e.z; } float gh=std::max(T.map(eye.x,eye.z),T.roadDist(eye.x,eye.z)<T.def.half+3?T.ground(eye.x,eye.z):-99.f)+.45f; if(eye.y<gh) eye.y=gh; }
    if(snap||h<1e-5f){ drift=snap?fd*lead.speed:drift; mark=target; } else { float3 v=(target-mark)/h; mark=target; if(length(v)<90) drift+=(v-drift)*g(9); } aim=snap?target:aim+drift*h; aim+=(target-aim)*g(5); const float d=std::max(1.f,length(aim-eye)), w=std::clamp(2*atanf(tall/d)*57.3f,lo,hi); fov=snap?w:fov+(w-fov)*g(6); snap=false; c.eye=eye; c.at=aim; c.fov=fov; return c; }

// A saved ride as numbers for a drawing: slidedata rides/<file>.bin > ride.json
// ride rows, ten a second: clock, x, z, metres from the middle, throttle, brake, km/h, km/h the bend allows, state, place, metres, steering, lean in degrees
#include "../src/ride.h"
#include <cstdio>
int main(int c,char**v){ RideReader R; if(c<2||!R.open(v[1])) return 1; const TrackDef*D=nullptr; for(auto&t:trackList()) if(t.id==R.h.track) D=&t; Track T; T.build(*D,"assets/cache",nullptr); Race r; r.trk=&T; r.laps=R.h.laps;
    printf("{\"track\":\"%s\",\"half\":%.2f,\"len\":%.0f,\"road\":[",T.def.name.c_str(),T.def.half,T.len); for(int i=0;i*8<T.len;i++){ auto p=T.at(i*8,0); printf("%s[%.1f,%.1f,%.1f]",i?",":"",p.x,p.z,p.y); } printf("],\"ride\":["); int n=0; bool first=true; std::string ev; float t=0;
    while(R.next(r)){ const Body&b=r.b[0]; const float now=R.old?n/60.f:r.clock; if(n++%6==0){ printf("%s[%.1f,%.1f,%.1f,%.2f,%.2f,%.2f,%.1f,%.1f,%d,%d,%.1f,%.2f,%.1f]",first?"":",",now,b.x,b.z,b.d,b.throttle,b.brake,b.speed*3.6f,T.val(T.vmax,b.s)*3.6f,b.state,b.place,b.s,b.steer,b.lean*57.3f); first=false; }
        for(auto&e:r.events){ const char*k=e.kind==FELL&&e.rider==0?"fell":e.kind==FELL&&e.by==0?"knocked":e.kind==FINISH&&e.rider==0?"finish":e.kind==LAP&&e.rider==0?"lap":nullptr; if(k){ char s[200]; const Body&q=r.b[std::max(0,e.rider)]; snprintf(s,sizeof s,"%s[\"%s\",%.1f,%.1f,%.1f]",ev.size()?",":"",k,now,q.x,q.z); ev+=s; } } }
    printf("],\"events\":[%s]}\n",ev.c_str()); }

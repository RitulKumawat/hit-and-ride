// A ride on disk: everybody and everything on the road, 60 times a second, squeezed one second at a time. Old rides (one rider, before v10) can still be read.
#pragma once
#include "race.h"
#include <compression.h>
#include <cstddef>
#include <cstring>
#include <string>
struct RideHead { char magic[4]={'K','M','0','5'}; int32_t body=sizeof(Body), car=sizeof(Car); char track[19]={}; int8_t paint=0; int32_t laps=0; uint32_t seed=0; };          // paint = colour of our bike + 1
struct RideWriter {
    FILE*f=nullptr; char*mem=nullptr; size_t len=0; FILE*m=nullptr; int n=0; std::vector<uint8_t> out;
    bool open(const std::string&p,const Race&r,int paint=0){ return open(fopen(p.c_str(),"wb"),r,paint); }
    bool open(FILE*to,const Race&r,int paint=0){ close(); f=to; if(!f) return false; RideHead h; strncpy(h.track,r.trk->def.id.c_str(),18); h.paint=int8_t(paint+1); h.laps=r.laps; h.seed=r.seed; fwrite(&h,sizeof h,1,f); n=0; return true; }
    void add(const Race&r,const std::vector<Event>&ev){ if(!f) return; if(!m) m=open_memstream(&mem,&len); r.write(m,ev); if(++n%60==0) flush(); }
    void flush(){ if(!m) return; fclose(m); m=nullptr; out.resize(len+4096); size_t k=compression_encode_buffer(out.data(),out.size(),(const uint8_t*)mem,len,nullptr,COMPRESSION_LZFSE); uint32_t h[2]={uint32_t(len),uint32_t(k)}; if(k){ fwrite(h,8,1,f); fwrite(out.data(),1,k,f); fflush(f); } free(mem); mem=nullptr; }
    void close(){ if(!f) return; flush(); fclose(f); f=nullptr; }
    ~RideWriter(){ close(); }
};
struct RideReader {
    RideHead h; bool old=false, items=true; FILE*f=nullptr,*m=nullptr; std::vector<uint8_t> raw,zip; int riders=1;
    bool open(const std::string&p){ return open(fopen(p.c_str(),"rb")); }
    bool open(FILE*from){ if(m) fclose(m); if(f) fclose(f); m=nullptr; f=from; if(!f) return false; char mg[4]; if(fread(mg,4,1,f)!=1) return false; rewind(f);
        if(!memcmp(mg,"KM03",4)){ struct{ char m[4]; int32_t body,riders; char track[20]; } o; if(fread(&o,sizeof o,1,f)!=1||o.body!=120) return false; old=true; riders=o.riders; memcpy(h.track,o.track,19); h.paint=0; return true; }
        items=!memcmp(mg,"KM05",4); return (items||!memcmp(mg,"KM04",4))&&fread(&h,sizeof h,1,f)==1&&h.body>=int(offsetof(Body,nitro))&&h.body<=int(sizeof(Body))&&h.car==sizeof(Car); }          // KM04 = before there was anything to collect
    bool next(Race&r){          // the next 1/60 s into r; false at the end
        if(old){ r.b.resize(riders); r.doll.resize(riders); r.car.clear(); r.events.clear(); for(auto&b:r.b){ float v[24]; int32_t i[6]; if(fread(v,sizeof v,1,f)!=1||fread(i,sizeof i,1,f)!=1) return false; b={}; memcpy((void*)&b,v,sizeof v); b.hint=i[0]; b.gear=i[1]; b.lap=i[2]; b.bike=i[3]; b.sect=i[4]; b.place=i[5]; } int32_t n; if(fread(&n,4,1,f)!=1||n<0||n>1000) return false; for(int k=0;k<n;k++){ struct{ int kind,rider; float p; } e; if(fread(&e,12,1,f)!=1) return false; r.events.push_back({e.kind,e.rider,e.p}); } r.t+=1/60.f; r.clock=r.b[0].lapT0; return true; }
        for(int go=0;go<2;go++){ if(m&&r.read(m,h.body,items)) return true; if(m){ fclose(m); m=nullptr; } uint32_t z[2]; if(fread(z,8,1,f)!=1||z[0]>64u<<20||z[1]>64u<<20) return false; zip.resize(z[1]); raw.resize(z[0]+1); if(fread(zip.data(),1,z[1],f)!=z[1]||compression_decode_buffer(raw.data(),z[0],zip.data(),z[1],nullptr,COMPRESSION_LZFSE)!=z[0]) return false; m=fmemopen(raw.data(),z[0],"rb"); if(!m) return false; }
        return false; }
    bool seek(int picture){          // the next call of next() gives this picture (60 a second); new rides only
        if(old||fseek(f,sizeof(RideHead),SEEK_SET)) return false; if(m){ fclose(m); m=nullptr; } for(int k=picture/60;k>0;k--){ uint32_t z[2]; if(fread(z,8,1,f)!=1||fseek(f,long(z[1]),SEEK_CUR)) return false; } Race r; for(int k=picture%60;k>0;k--) if(!next(r)) return false; return true; }
    ~RideReader(){ if(m) fclose(m); if(f) fclose(f); }
};
// the same, kept in memory for the replay after the race
struct Tape { char*p=nullptr; size_t n=0; RideWriter w;
    void roll(const Race&r,int paint){ w.open(open_memstream(&p,&n),r,paint); } void add(const Race&r,const std::vector<Event>&ev){ if(n<300u<<20) w.add(r,ev); } void stop(){ w.close(); }
    bool load(const std::string&file){ FILE*g=fopen(file.c_str(),"rb"); if(!g) return false; fseek(g,0,SEEK_END); n=size_t(ftell(g)); rewind(g); p=(char*)malloc(n+1); bool ok=fread(p,1,n,g)==n; fclose(g); return ok; }
    ~Tape(){ w.close(); free(p); } };
// The race moves in steps, the screen shows moments between two steps: without this, slow motion stutters. u = 0: a, 1: b
inline void between(const Race&a,const Race&b,float u,Race&o){
    o=b; if(a.b.size()!=b.b.size()||a.car.size()!=b.car.size()||u>=1) return; o.t=a.t+(b.t-a.t)*u; o.clock=a.clock+(b.clock-a.clock)*u; const float C=6.2831853f; auto turn=[&](float p,float q){ return p+remainderf(q-p,C)*u; };
    for(size_t i=0;i<b.b.size();i++){ const Body&x=a.b[i],&y=b.b[i]; Body&z=o.b[i]; if(x.state!=y.state||hypotf(x.x-y.x,x.z-y.z)>4) continue; const float*p=(const float*)&x,*q=(const float*)&y; float*r=(float*)&z; for(size_t k=0;k<offsetof(Body,hint)/4;k++) r[k]=p[k]+(q[k]-p[k])*u;
        z.yaw=turn(x.yaw,y.yaw); z.fyaw=turn(x.fyaw,y.fyaw); z.wheel=turn(x.wheel,y.wheel); z.fph=fabsf(y.fph-x.fph)>.5f?y.fph:z.fph; if(fabsf(y.s-x.s)>50) z.s=y.s; if(y.actT<x.actT) z.actT=y.actT; if(y.stateT<x.stateT) z.stateT=y.stateT;
        if(y.state!=RIDING&&y.state!=AWAY&&i<a.doll.size()) for(int k=0;k<15;k++) o.doll[i].p[k]=a.doll[i].p[k]+(b.doll[i].p[k]-a.doll[i].p[k])*u; }
    for(size_t i=0;i<b.car.size();i++){ const Car&x=a.car[i],&y=b.car[i]; Car&z=o.car[i]; if(x.model!=y.model||hypotf(x.x-y.x,x.z-y.z)>4) continue; const float*p=(const float*)&x,*q=(const float*)&y; float*r=(float*)&z; for(size_t k=0;k<offsetof(Car,model)/4;k++) r[k]=p[k]+(q[k]-p[k])*u; z.yaw=turn(x.yaw,y.yaw); z.wheel=turn(x.wheel,y.wheel); if(fabsf(y.s-x.s)>50) z.s=y.s; } }

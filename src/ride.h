// A ride on disk: everybody and everything on the road, 60 times a second, squeezed one second at a time. Old rides (one rider, before v10) can still be read.
#pragma once
#include "race.h"
#include <compression.h>
#include <cstring>
#include <string>
struct RideHead { char magic[4]={'K','M','0','4'}; int32_t body=sizeof(Body), car=sizeof(Car); char track[19]={}; int8_t paint=0; int32_t laps=0; uint32_t seed=0; };          // paint = colour of our bike + 1
struct RideWriter {
    FILE*f=nullptr; char*mem=nullptr; size_t len=0; FILE*m=nullptr; int n=0; std::vector<uint8_t> out;
    bool open(const std::string&p,const Race&r,int paint=0){ close(); f=fopen(p.c_str(),"wb"); if(!f) return false; RideHead h; strncpy(h.track,r.trk->def.id.c_str(),18); h.paint=int8_t(paint+1); h.laps=r.laps; h.seed=r.seed; fwrite(&h,sizeof h,1,f); n=0; return true; }
    void add(const Race&r,const std::vector<Event>&ev){ if(!f) return; if(!m) m=open_memstream(&mem,&len); r.write(m,ev); if(++n%60==0) flush(); }
    void flush(){ if(!m) return; fclose(m); m=nullptr; out.resize(len+4096); size_t k=compression_encode_buffer(out.data(),out.size(),(const uint8_t*)mem,len,nullptr,COMPRESSION_LZFSE); uint32_t h[2]={uint32_t(len),uint32_t(k)}; if(k){ fwrite(h,8,1,f); fwrite(out.data(),1,k,f); fflush(f); } free(mem); mem=nullptr; }
    void close(){ if(!f) return; flush(); fclose(f); f=nullptr; }
    ~RideWriter(){ close(); }
};
struct RideReader {
    RideHead h; bool old=false; FILE*f=nullptr,*m=nullptr; std::vector<uint8_t> raw,zip; int riders=1;
    bool open(const std::string&p){ f=fopen(p.c_str(),"rb"); if(!f) return false; char mg[4]; if(fread(mg,4,1,f)!=1) return false; rewind(f);
        if(!memcmp(mg,"KM03",4)){ struct{ char m[4]; int32_t body,riders; char track[20]; } o; if(fread(&o,sizeof o,1,f)!=1||o.body!=120) return false; old=true; riders=o.riders; memcpy(h.track,o.track,19); h.paint=0; return true; }
        return !memcmp(mg,"KM04",4)&&fread(&h,sizeof h,1,f)==1&&h.body==sizeof(Body)&&h.car==sizeof(Car); }
    bool next(Race&r){          // the next 1/60 s into r; false at the end
        if(old){ r.b.resize(riders); r.doll.resize(riders); r.car.clear(); r.events.clear(); for(auto&b:r.b){ float v[24]; int32_t i[6]; if(fread(v,sizeof v,1,f)!=1||fread(i,sizeof i,1,f)!=1) return false; b={}; memcpy((void*)&b,v,sizeof v); b.hint=i[0]; b.gear=i[1]; b.lap=i[2]; b.bike=i[3]; b.sect=i[4]; b.place=i[5]; } int32_t n; if(fread(&n,4,1,f)!=1||n<0||n>1000) return false; for(int k=0;k<n;k++){ struct{ int kind,rider; float p; } e; if(fread(&e,12,1,f)!=1) return false; r.events.push_back({e.kind,e.rider,e.p}); } r.t+=1/60.f; r.clock=r.b[0].lapT0; return true; }
        for(int go=0;go<2;go++){ if(m&&r.read(m)) return true; if(m){ fclose(m); m=nullptr; } uint32_t z[2]; if(fread(z,8,1,f)!=1||z[0]>64u<<20||z[1]>64u<<20) return false; zip.resize(z[1]); raw.resize(z[0]+1); if(fread(zip.data(),1,z[1],f)!=z[1]||compression_decode_buffer(raw.data(),z[0],zip.data(),z[1],nullptr,COMPRESSION_LZFSE)!=z[0]) return false; m=fmemopen(raw.data(),z[0],"rb"); if(!m) return false; }
        return false; }
    ~RideReader(){ if(m) fclose(m); if(f) fclose(f); }
};

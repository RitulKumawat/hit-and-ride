// Writes a song to a WAV file, to listen to it or measure it.   ./songs coast out.wav
#include "music.h"
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstring>
int main(int c,char**v){ auto t0=std::chrono::steady_clock::now(); Tune t=compose(v[1]); double s=std::chrono::duration<double>(std::chrono::steady_clock::now()-t0).count(); uint32_t n=t.len()*4; FILE*o=fopen(v[2],"wb"); auto u4=[&](uint32_t x){ fwrite(&x,4,1,o); }; auto u2=[&](uint16_t x){ fwrite(&x,2,1,o); }; fwrite("RIFF",4,1,o); u4(36+n); fwrite("WAVEfmt ",8,1,o); u4(16); u2(1); u2(2); u4(48000); u4(192000); u2(4); u2(16); fwrite("data",4,1,o); u4(n); for(int i=0;i<t.len();i++){ int16_t a[2]={int16_t(t.l[i]*32767),int16_t(t.r[i]*32767)}; fwrite(a,4,1,o); } fclose(o); printf("%s: %.1f s of music in %.1f s\n",t.name.c_str(),t.len()/48000.,s); }

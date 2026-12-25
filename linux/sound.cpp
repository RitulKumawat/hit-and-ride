// The way from Sound::render to the loudspeakers: SDL, which talks to PipeWire. If the headphones are pulled out or another device is chosen, it moves over by itself.
#include "../src/sound.h"
#include "sound.h"
#include <SDL3/SDL.h>
#include <time.h>
static std::atomic<float> worst_{0}; float soundLoad(){ return worst_.exchange(0); }
static double now_(){ timespec t; clock_gettime(CLOCK_MONOTONIC,&t); return double(t.tv_sec)+double(t.tv_nsec)*1e-9; }
static void SDLCALL feed(void*me,SDL_AudioStream*s,int more,int){          // SDL asks for the next bytes, in a thread of its own
    static float L[1024],R[1024],m[2048]; for(int n=more/8;n>0;){ const int k=std::min(n,1024); const double t=now_(); ((Sound*)me)->render(L,R,nullptr,nullptr,k); const float load=float((now_()-t)*48000/k); if(load>worst_) worst_=load; for(int i=0;i<k;i++){ m[i*2]=L[i]; m[i*2+1]=R[i]; } SDL_PutAudioStreamData(s,m,k*8); n-=k; } }
void Sound::start(){
    if(getenv("MUTE")||live) return; SDL_SetHint(SDL_HINT_AUDIO_DEVICE_SAMPLE_FRAMES,"512"); SDL_SetHint(SDL_HINT_AUDIO_DEVICE_STREAM_ROLE,"game"); const SDL_AudioSpec f={SDL_AUDIO_F32,2,48000};          // 512 = a hundredth of a second
    SDL_AudioStream*s=SDL_InitSubSystem(SDL_INIT_AUDIO)?SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK,&f,feed,this):nullptr; if(!s){ fprintf(stderr,"no sound: %s\n",SDL_GetError()); return; } live=s; SDL_ResumeAudioStreamDevice(s); }
void Sound::stop(){ if(live){ SDL_DestroyAudioStream((SDL_AudioStream*)live); live=nullptr; } }

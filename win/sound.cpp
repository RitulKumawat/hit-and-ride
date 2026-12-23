// The way from Sound::render to the loudspeakers: WASAPI. If the headphones are pulled out or another device is chosen, it moves over by itself.
#include "../src/sound.h"
#undef fclose
#undef fflush
#undef rename
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <initguid.h>
#include <audioclient.h>
#include <avrt.h>
#include <mmdeviceapi.h>
#include <thread>
static const CLSID kEnumerator={0xBCDE0395,0xE52F,0x467C,{0x8E,0x3D,0xC4,0x57,0x92,0x91,0x69,0x2E}}; static const IID iEnumerator={0xA95664D2,0x9614,0x4F35,{0xA7,0x46,0xDE,0x8D,0xB6,0x36,0x17,0xE6}}, iClient={0x1CB9AD4C,0xDBFA,0x4C32,{0xB1,0x78,0xC2,0xF5,0x68,0xA7,0x03,0xB2}}, iRender={0xF294ACFC,0x3146,0x4483,{0xA7,0xBF,0xAD,0xDC,0xA7,0xC2,0x60,0xE2}};
namespace { struct Out { std::atomic<bool> stop{false}; std::thread t; }; }
static bool feed(Sound*me,Out&o,IMMDeviceEnumerator*en){          // until it is stopped (false) or the device goes away or changes (true)
    IMMDevice*d=nullptr; IAudioClient*c=nullptr; IAudioRenderClient*r=nullptr; HANDLE ev=CreateEventW(nullptr,FALSE,FALSE,nullptr); LPWSTR id=nullptr; bool fine=false; UINT32 room=0;
    WAVEFORMATEX f={}; f.wFormatTag=3; f.nChannels=2; f.nSamplesPerSec=48000; f.wBitsPerSample=32; f.nBlockAlign=8; f.nAvgBytesPerSec=48000*8;          // 3 = floating point numbers
    if(SUCCEEDED(en->GetDefaultAudioEndpoint(eRender,eConsole,&d))&&SUCCEEDED(d->GetId(&id))&&SUCCEEDED(d->Activate(iClient,CLSCTX_ALL,nullptr,(void**)&c))&&SUCCEEDED(c->Initialize(AUDCLNT_SHAREMODE_SHARED,AUDCLNT_STREAMFLAGS_EVENTCALLBACK|0x80000000u|0x08000000u,300000,0,&f,nullptr))&&SUCCEEDED(c->SetEventHandle(ev))&&SUCCEEDED(c->GetBufferSize(&room))&&SUCCEEDED(c->GetService(iRender,(void**)&r))&&SUCCEEDED(c->Start())) fine=true;          // the two numbers: convert to whatever the device wants, in good quality
    std::vector<float> L(4096),R(4096); int checks=0; while(fine&&!o.stop){ if(WaitForSingleObject(ev,500)!=WAIT_OBJECT_0&&++checks>4) break; UINT32 used=0; if(FAILED(c->GetCurrentPadding(&used))) break; UINT32 n=std::min<UINT32>(room-used,4096); if(!n) continue; BYTE*p=nullptr; if(FAILED(r->GetBuffer(n,&p))) break; me->render(L.data(),R.data(),nullptr,nullptr,int(n)); float*q=(float*)p; for(UINT32 i=0;i<n;i++){ q[i*2]=L[i]; q[i*2+1]=R[i]; } if(FAILED(r->ReleaseBuffer(n,0))) break;
        static int at=0; if(++at%100==0){ IMMDevice*now=nullptr; LPWSTR who=nullptr; bool other=false; if(SUCCEEDED(en->GetDefaultAudioEndpoint(eRender,eConsole,&now))&&SUCCEEDED(now->GetId(&who))) other=wcscmp(who,id)!=0; if(who) CoTaskMemFree(who); if(now) now->Release(); if(other) break; } }          // once a second: is this still the device Windows plays on?
    if(c) c->Stop(); if(r) r->Release(); if(c) c->Release(); if(d) d->Release(); if(id) CoTaskMemFree(id); CloseHandle(ev); return !o.stop; }
void Sound::start(){ if(getenv("MUTE")||live) return; auto*o=new Out; live=o; o->t=std::thread([this,o]{ CoInitializeEx(nullptr,COINIT_MULTITHREADED); DWORD task=0; HANDLE h=AvSetMmThreadCharacteristicsW(L"Pro Audio",&task); IMMDeviceEnumerator*en=nullptr; if(SUCCEEDED(CoCreateInstance(kEnumerator,nullptr,CLSCTX_ALL,iEnumerator,(void**)&en))){ while(feed(this,*o,en)) for(int i=0;i<5&&!o->stop;i++) Sleep(100); en->Release(); } else fprintf(stderr,"no sound\n"); if(h) AvRevertMmThreadCharacteristics(h); CoUninitialize(); }); }
void Sound::stop(){ if(auto*o=(Out*)live){ o->stop=true; o->t.join(); delete o; live=nullptr; } }

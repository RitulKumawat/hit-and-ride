// Android: the files of the game travel inside the APK and are unpacked once; the screen is the controller.
#include "android.h"
#include "../src/game.h"
#include <SDL3/SDL.h>
#include <SDL3/SDL_system.h>
#include <unistd.h>

static bool unpack(const std::string&root){
    size_t n=0; char*list=(char*)SDL_LoadFile("files.txt",&n); if(!list) return true;          // a small APK (-PnoAssets): what an earlier, full one unpacked stays
    size_t had=0; char*old=(char*)SDL_LoadFile((root+"/files.txt").c_str(),&had); const bool same=old&&had==n&&!memcmp(old,list,n); SDL_free(old);
    std::istringstream in(std::string(list,n)); SDL_free(list); std::string line, path; long long bytes;
    while(!same&&in>>bytes&&std::getline(in>>std::ws,path)){ const std::string to=root+"/"+path;
        for(size_t i=root.size()+1;i<to.size();i++) if(to[i]=='/') mkdir(to.substr(0,i).c_str(),0755);
        SDL_IOStream*a=SDL_IOFromFile(path.c_str(),"rb"),*b=SDL_IOFromFile(to.c_str(),"wb"); if(!a||!b){ fprintf(stderr,"cannot unpack %s: %s\n",path.c_str(),SDL_GetError()); return false; }
        static char buf[1<<20]; for(size_t k;(k=SDL_ReadIO(a,buf,sizeof buf));) if(SDL_WriteIO(b,buf,k)!=k){ fprintf(stderr,"no room for %s\n",path.c_str()); return false; }
        SDL_CloseIO(a); if(!SDL_CloseIO(b)) return false; }
    if(!same) if(FILE*ok=fopen((root+"/assets/.complete").c_str(),"wb")) fclose(ok);          // the APK leaves dot files out
    SDL_IOStream*f=SDL_IOFromFile((root+"/files.txt").c_str(),"wb"); if(f){ std::string s=in.str(); SDL_WriteIO(f,s.data(),s.size()); SDL_CloseIO(f); } return true; }

std::string androidStart(int argc,char**argv){
    const char*e=SDL_GetAndroidExternalStoragePath(); if(!e) e=SDL_GetAndroidInternalStoragePath(); if(!e) return ""; const std::string root=e;
    freopen((root+"/log.txt").c_str(),"w",stderr); setvbuf(stderr,nullptr,_IOLBF,0); dup2(fileno(stderr),fileno(stdout));
    for(int i=1;i<argc;i++) if(char*q=strchr(argv[i],'=')) if(argv[i][0]!='-'){ setenv(std::string(argv[i],q).c_str(),q+1,1); }          // LOG=1 and the like
    SDL_SetHint(SDL_HINT_ORIENTATIONS,"LandscapeLeft LandscapeRight"); SDL_SetHint(SDL_HINT_ANDROID_TRAP_BACK_BUTTON,"1");
    if(!unpack(root)||access((root+"/assets/.complete").c_str(),R_OK)){ SDL_ShowSimpleMessageBox(SDL_MESSAGEBOX_ERROR,"HIT & RIDE","The files of the game could not be unpacked (not enough space?).",nullptr); return ""; }
    return root; }

// ---- touch. Places are in menu units: the page is 1080 high, W wide; x below zero counts from the right edge
struct Button { float x,y,r; uint32_t pad; const char*name; };
static const Button RIDING_[]={{-190,890,140,0,"GAS"},{-500,940,105,0,"BRAKE"},{-170,620,85,PAD_A,"NITRO"},{-400,700,95,PAD_X,"HIT"},{-660,790,95,PAD_B,"KICK"}};
static const Button PAUSE_={-90,330,55,PAD_START,"II"}, BACK_={90,990,60,PAD_B,"BACK"}, OK_={-90,990,60,PAD_A,"OK"};
static int page_=0; static float W_=1920; static constexpr float SX=300,SY=850,SR=190;          // the steering pad
static std::vector<Button> shown(){
    std::vector<Button> v; if(page_==Game::RIDE){ v.assign(std::begin(RIDING_),std::end(RIDING_)); v.push_back(PAUSE_); } else if(page_!=Game::LOADING){ v.push_back(BACK_); if(page_!=Game::HOME) v.push_back(OK_); }
    for(auto&b:v) if(b.x<0) b.x+=W_; return v; }
void touchDraw(UI&u,int page){
    page_=page; W_=u.W; const float4 dim=simd_make_float4(0,0,0,.28f), ink=simd_make_float4(1,1,1,.75f);
    for(auto&b:shown()){ u.box(b.x-b.r,b.y-b.r,b.r*2,b.r*2,dim,b.r); u.text(b.name,b.x,b.y+b.r*.13f,b.r*.38f,ink,BOLD,1); }
    if(page==Game::RIDE){ u.box(SX-SR,SY-70,SR*2,140,dim,70); u.text("<",SX-SR*.6f,SY+22,70,ink,BOLD,1); u.text(">",SX+SR*.6f,SY+22,70,ink,BOLD,1); } }
void touchRead(PadState&o){
    const std::vector<Button> v=shown(); int nd=0; SDL_TouchID*d=SDL_GetTouchDevices(&nd);
    for(int i=0;i<nd;i++){ int nf=0; SDL_Finger**f=SDL_GetTouchFingers(d[i],&nf); for(int j=0;j<nf;j++){ const float x=f[j]->x*W_, y=f[j]->y*1080;
            for(auto&b:v) if((x-b.x)*(x-b.x)+(y-b.y)*(y-b.y)<b.r*b.r*1.3f){ o.down|=b.pad; if(b.name[0]=='G') o.r2=1; else if(!strcmp(b.name,"BRAKE")) o.l2=1; }
            if(page_==Game::RIDE&&x<SX+SR*1.8f&&y>SY-260) o.x=std::clamp((x-SX)/(SR*.8f),-1.f,1.f); }
        SDL_free(f); }
    SDL_free(d); }

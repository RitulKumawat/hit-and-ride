// Draws one frame: shadows, grass, surfaces, light, particles, upscaling, bloom, film look, menus.
#pragma once
#import <Metal/Metal.h>
#import <MetalFX/MetalFX.h>
#include "models.h"
#include "cars.h"
#include "props.h"
#include "flora.h"
#include "pickups.h"
#include "race.h"
#include "ui.h"
#include <map>
#include <memory>
struct Camera { float3 eye, at; float fov=62, roll=0; };
struct Look { float3 paint=v3(.50f,.016f,.012f), suit=v3(.42f,.012f,.010f), trim=v3(.62f,.60f,.57f); };   // colours of one rider
// eyes = we look out of the helmet of "who", so it is not drawn; bare = parked bikes without riders; only the one called who has its lamps on
struct View { const Race*race=nullptr; const std::vector<Look>*looks=nullptr; Camera cam; int who=0; float t=0, blur=0, black=0, rain=0; bool cut=false, bare=false, eyes=false; const std::vector<Sprite>*sprites=nullptr; const std::vector<Light>*lights=nullptr; };
struct World {                    // everything that belongs to one track
    Track trk; Props props; FloraSet flora; std::vector<FloraDraw> floraDraws; id<MTLTexture> ground[8],land,landNrm,info,hill,sky,env,envD; id<MTLBuffer> roadVB,roadIB,lampB,lampCells; std::vector<int> roadAt[2]; float sunRot=0; float3 sunDir, sunSky;
};
struct Renderer {
    id<MTLDevice> dev; id<MTLCommandQueue> q; int OW=0,OH=0,W=0,H=0,MW=0,MH=0; UI ui; Models models; CarModels cars; PickupModels things; std::shared_ptr<World> w; float ss=.6f, ssMin=.42f, ssMax=.67f; float gpuMs=0; int drawing=0; float apart[2]={0,0};   // for films: 1 = only the triangles, 2 = every flat tree in orange; bikes come apart from second .. to second ..   ss = how much smaller the picture is before upscaling
    void init(const std::string&root); void loadModels(); void resize(int outW,int outH,float ssMin,float ssMax); std::shared_ptr<World> build(const TrackDef&d,std::function<void(float,const char*)> progress=nullptr); void blank(id<MTLTexture> out,id<MTLCommandBuffer> cb);      // blank = only the menu, no world
    void render(const View&v,id<MTLTexture> out,id<MTLCommandBuffer> cb); void readStamps(); void printStamps(); float4 light() const;      // PROFILE=1: how long each part of the frame takes
private:
    std::string root; id<MTLLibrary> lib; long frame=0; const World*drawn=nullptr; bool hold=true;             // hold = first frame, there is no past to blend with
    id<MTLRenderPipelineState> pTerrain,pRoad,pWater,pGrass,pMesh,pMeshL,pInst,pInstL,pSky,pWall,pNeon,pRain, pWire,pLight,pPost,pSprite,sMesh,sInst,sInstA; id<MTLComputePipelineState> cPlain,cDown,cUp,cMeter,cGrass,cArgs,cEnv,cEnvF,cHill;
    id<MTLDepthStencilState> ds; id<MTLTexture> g0,g1,g2,vel,em,depth,hdr,taa[2],shadow,bloom[6],bloomU[6],white; id<MTLFXTemporalScaler> fx;
    id<MTLTexture> noise,waves,canopy,black,airT; id<MTLComputePipelineState> cAir; id<MTLRenderPipelineState> pFlora,pImp,sFlora,sImp,pBake; id<MTLComputePipelineState> cFlora,cFloraArgs; id<MTLBuffer> floraI,floraC,floraA; id<MTLBuffer> ringIB,discIB,blades,bargs; std::vector<int> ringAt,discAt;
    id<MTLBuffer> instB[3],boneB[3],sprB[3],meterB; Frame prev; std::vector<float4x4> prevRoot,prevStand,prevSuit,prevTool,prevCar; std::vector<float> prevWheel,prevCarW; std::vector<float3> chain; Mesh bat,link,baton,copKit,stand;
    id<MTLCounterSampleBuffer> stamps; std::vector<std::string> stampName; std::map<std::string,double> stampSum; int stampN=0; void stamp(MTLRenderPassDescriptor*r,const char*n); id<MTLComputeCommandEncoder> compute(id<MTLCommandBuffer> cb,const char*n);
    void loadSky(World&w); void loadLand(World&w); void loadRoad(World&w);
};

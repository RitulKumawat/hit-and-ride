// Draws one frame: shadows, grass, surfaces, light, particles, upscaling, bloom, film look, menus.
#pragma once
#import <Metal/Metal.h>
#import <MetalFX/MetalFX.h>
#include "models.h"
#include "props.h"
#include "race.h"
#include "ui.h"
#include <map>
struct Camera { float3 eye, at; float fov=62, roll=0; };
struct Look { float3 paint=v3(.50f,.016f,.012f), suit=v3(.42f,.012f,.010f), trim=v3(.62f,.60f,.57f); };   // colours of one rider
struct View { const Race*race=nullptr; const std::vector<Look>*looks=nullptr; Camera cam; float t=0, blur=0, black=0; bool cut=false; const std::vector<Sprite>*sprites=nullptr; const std::vector<Light>*lights=nullptr; };
struct Renderer {
    id<MTLDevice> dev; id<MTLCommandQueue> q; int OW=0,OH=0,W=0,H=0,MW=0,MH=0; UI ui; Models models; Props props; float ss=.6f, ssMin=.42f, ssMax=.67f; float gpuMs=0;   // ss = how much smaller the picture is before upscaling
    void init(const std::string&root); void resize(int outW,int outH,float ssMin,float ssMax); void load(const Track&t);
    void render(const View&v,id<MTLTexture> out,id<MTLCommandBuffer> cb); void readStamps(); void printStamps();      // PROFILE=1: how long each part of the frame takes
private:
    std::string root; id<MTLLibrary> lib; const Track*trk=nullptr; long frame=0; bool hold=true;             // hold = first frame, there is no past to blend with
    id<MTLRenderPipelineState> pTerrain,pRoad,pWater,pGrass,pMesh,pMeshL,pInst,pInstL,pSky,pLight,pPost,pSprite,sMesh,sInst,sInstA; id<MTLComputePipelineState> cDown,cUp,cGrass,cArgs,cEnv,cEnvF,cHill;
    id<MTLDepthStencilState> ds; id<MTLTexture> g0,g1,g2,vel,depth,hdr,taa[2],shadow,sky,env,envD,bloom[6],bloomU[6],white; id<MTLFXTemporalScaler> fx;
    id<MTLTexture> ground[8],land,landNrm,info,hill,noise,waves; id<MTLBuffer> ringIB,discIB,roadVB,roadIB,blades,bargs,lampB,lampCells; int ringN,discN; std::vector<int> roadAt[2];
    id<MTLBuffer> instB[3],boneB[3],sprB[3]; Frame prev; std::vector<float4x4> prevRoot; std::vector<float> prevWheel; float sunRot; float3 sunDir;
    id<MTLCounterSampleBuffer> stamps; std::vector<std::string> stampName; std::map<std::string,double> stampSum; int stampN=0; void stamp(MTLRenderPassDescriptor*r,const char*n); id<MTLComputeCommandEncoder> compute(id<MTLCommandBuffer> cb,const char*n);
    void loadSky(const TrackDef&d); void loadLand(const Track&t); void loadRoad(const Track&t);
};

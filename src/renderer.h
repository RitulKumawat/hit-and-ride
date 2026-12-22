#pragma once
#import <Metal/Metal.h>
#import <MetalFX/MetalFX.h>
#include "assets.h"
#include "rider.h"
#include "game.h"
#include <map>
struct Camera { float3 eye, at; float fov=62, roll=0; };
struct Chunk { Mesh mesh; std::vector<Inst> rock, bush[3]; };
struct Renderer {
    id<MTLDevice> dev; id<MTLCommandQueue> q; int W,H,OW,OH; long frame=0; bool hold=true;      // hold: first frame has no history
    void init(const std::string&root,int w,int h,int ow,int oh,const std::string&sky);
    void render(const Game&g,const Camera&c,id<MTLTexture> out,id<MTLCommandBuffer> cb);
private:
    id<MTLRenderPipelineState> pTerrain,pWater,pGrass,pMesh,pInst,pSky,pLight,pPost,sTerrain,sMesh,sInst,sInstA; id<MTLComputePipelineState> cDown,cUp,cGrass,cArgs; id<MTLBuffer> blades,bargs;
    id<MTLDepthStencilState> dsG,dsS; id<MTLTexture> g0,g1,g2,vel,depth,hdr,taa,shadow,sky,env,envD,bloom[6],bloomU[6],white; id<MTLFXTemporalScaler> fx;
    id<MTLTexture> ground[12]; id<MTLBuffer> ringIB,discIB; int ringN,discN;
    Mesh bike[4],bikeLo[4],rider,helmet,rock,rockLo,bush[3][3]; Rider rig; Frame prev; float4x4 prevRoot; float prevWheel=0; std::vector<float4x4> J[2]; float sunRot; float3 sunDir;
    std::map<int,Chunk> chunks; id<MTLBuffer> inst[3]; Chunk&chunk(int i);
    void loadBike(const std::string&),loadRider(const std::string&),loadProps(const std::string&),loadSky(const std::string&,id<MTLLibrary>);
};

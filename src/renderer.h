#pragma once
#import <Metal/Metal.h>
#include "game.h"
#include <string>
struct Camera { float3 eye, at; float fov=62, roll=0; };
struct Renderer {
    id<MTLDevice> dev; id<MTLCommandQueue> q;
    void init(const std::string&root,int w,int h);
    void render(const Game&g,const Camera&c,id<MTLTexture> out,id<MTLCommandBuffer> cb);
    int W,H; id<MTLTexture> depth; id<MTLDepthStencilState> ds; id<MTLRenderPipelineState> box,ground;
};

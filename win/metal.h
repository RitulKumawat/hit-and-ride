// A small Metal for Windows. The renderer talks to these classes with Metal's own words (command buffers, encoders, setBytes ...);
// metal.cpp says the same to Direct3D 11. Only what this game needs is here. The shaders are in win/shaders, translated to HLSL.
#pragma once
#include <memory>
#include <mutex>
#include <string>
#include <vector>
#include <cstdint>
template<class T> using id=std::shared_ptr<T>;

enum MTLPixelFormat { MTLPixelFormatInvalid, MTLPixelFormatR8Unorm, MTLPixelFormatRGBA8Unorm, MTLPixelFormatRGBA8Unorm_sRGB, MTLPixelFormatBGRA8Unorm_sRGB, MTLPixelFormatRGBA16Float, MTLPixelFormatRG16Float, MTLPixelFormatRG11B10Float, MTLPixelFormatDepth32Float, MTLPixelFormatR16Unorm, MTLPixelFormatR16Float, MTLPixelFormatRG16Snorm, MTLPixelFormatRGB9E5Float };
enum MTLLoadAction { MTLLoadActionDontCare, MTLLoadActionLoad, MTLLoadActionClear };
enum MTLPrimitiveType { MTLPrimitiveTypeTriangle, MTLPrimitiveTypeTriangleStrip };
enum MTLIndexType { MTLIndexTypeUInt32 };
enum MTLTriangleFillMode { MTLTriangleFillModeFill, MTLTriangleFillModeLines };
enum MTLDepthClipMode { MTLDepthClipModeClip, MTLDepthClipModeClamp };
struct MTLSize { int width,height,depth; }; inline MTLSize MTLSizeMake(int w,int h,int d){ return {w,h,d}; }
struct MTLViewport { double originX,originY,width,height,znear,zfar; };
[[noreturn]] void die(const std::string&what);

struct MTLTexture {
    int width=0,height=0,arrayLength=1,mips=1; MTLPixelFormat format=MTLPixelFormatInvalid; struct Impl; std::unique_ptr<Impl> d; MTLTexture(); ~MTLTexture();
    void replaceRegion(int x,int y,int w,int h,int slice,const void*px,int row);            // new dots for a part of the biggest level
    void getBytes(void*px,int row);                                                         // the whole picture back to the processor (waits for the graphics chip)
};
enum { BufferIndex=1, BufferDynamic=2, BufferRW=4, BufferRaw=8, BufferIndirect=16 };        // indices; written by the processor every frame; written by shaders; seen as bytes, not as records; arguments for drawing
struct MTLBuffer {
    size_t length=0; int stride=0, kind=0; void*contents=nullptr; struct Impl; std::unique_ptr<Impl> d; MTLBuffer(); ~MTLBuffer();
    void didModify(size_t bytes);                                                           // the first bytes of contents have changed (BufferDynamic)
    void readBack(void*to,size_t bytes);
};
struct MTLRenderPipelineState { struct Impl; std::unique_ptr<Impl> d; MTLRenderPipelineState(); ~MTLRenderPipelineState(); };
struct MTLComputePipelineState { struct Impl; std::unique_ptr<Impl> d; MTLComputePipelineState(); ~MTLComputePipelineState(); };
struct MTLDepthStencilState {};
struct MTLLibrary {}; struct MTLCounterSampleBuffer {};

struct MTLRenderPassDescriptor {
    struct Attachment { id<MTLTexture> texture; int slice=0; MTLLoadAction loadAction=MTLLoadActionDontCare; float clearColor[4]={}; float clearDepth=0; }; Attachment colorAttachments[5], depthAttachment; std::string name; };
struct Commands;                                                                            // what is bound now
struct MTLRenderCommandEncoder {
    void setRenderPipelineState(const id<MTLRenderPipelineState>&p); void setDepthStencilState(const id<MTLDepthStencilState>&s); void setDepthClipMode(MTLDepthClipMode m); void setDepthBias(float bias,float slope,float clamp); void setTriangleFillMode(MTLTriangleFillMode m); void setViewport(const MTLViewport&v);
    void setVertexBytes(const void*p,size_t n,int at); void setFragmentBytes(const void*p,size_t n,int at); void setVertexBuffer(const id<MTLBuffer>&b,size_t offset,int at); void setVertexBufferOffset(size_t offset,int at); void setFragmentBuffer(const id<MTLBuffer>&b,size_t offset,int at); void setVertexTexture(const id<MTLTexture>&t,int at); void setFragmentTexture(const id<MTLTexture>&t,int at);
    void drawPrimitives(MTLPrimitiveType t,int start,int count,int instances=1); void drawPrimitives(MTLPrimitiveType t,const id<MTLBuffer>&args,size_t offset);
    void drawIndexedPrimitives(MTLPrimitiveType t,int count,MTLIndexType it,const id<MTLBuffer>&ib,size_t offset,int instances=1); void drawIndexedPrimitives(MTLPrimitiveType t,MTLIndexType it,const id<MTLBuffer>&ib,size_t offset,const id<MTLBuffer>&args,size_t argOffset);
    void endEncoding(); Commands*c=nullptr; };
struct MTLComputeCommandEncoder {
    void setComputePipelineState(const id<MTLComputePipelineState>&p); void setBytes(const void*p,size_t n,int at); void setBuffer(const id<MTLBuffer>&b,size_t offset,int at); void setTexture(const id<MTLTexture>&t,int at,int level=0);      // level = which size of the picture is written to
    void dispatchThreads(MTLSize n,MTLSize group); void endEncoding(); Commands*c=nullptr; };
struct MTLBlitCommandEncoder {
    void clearBuffer(const id<MTLBuffer>&b); void generateMipmapsForTexture(const id<MTLTexture>&t); void copyFromTexture(const id<MTLTexture>&from,int slice,int level,const id<MTLTexture>&to,int toSlice,int toLevel); void endEncoding(){} };
// One command buffer at a time talks to the graphics chip: from the moment it is made until commit(), other threads wait
struct MTLCommandBuffer {
    MTLCommandBuffer(); ~MTLCommandBuffer(); id<MTLRenderCommandEncoder> renderCommandEncoderWithDescriptor(const MTLRenderPassDescriptor&r); id<MTLComputeCommandEncoder> computeCommandEncoder(const char*name=nullptr); id<MTLBlitCommandEncoder> blitCommandEncoder(); void commit(); void waitUntilCompleted(); double gpuMs();          // gpuMs: after waitUntilCompleted
private: std::unique_lock<std::recursive_mutex> hold; int clock=-1; };
struct MTLCommandQueue { id<MTLCommandBuffer> commandBuffer(){ return std::make_shared<MTLCommandBuffer>(); } };
struct MTLDevice {
    id<MTLCommandQueue> newCommandQueue(){ return std::make_shared<MTLCommandQueue>(); }
    id<MTLTexture> newTexture(MTLPixelFormat f,int w,int h,bool write=false,int layers=1,int mips=1);                  // empty: drawn or calculated later
    id<MTLTexture> newTexture(MTLPixelFormat f,int w,int h,const void*px,int row,int mips);                            // from memory; the smaller sizes are worked out here. mips: 0 = all of them
    id<MTLBuffer> newBuffer(const void*p,size_t bytes,int stride,int kind=0);
    struct Pipe { const char*vs,*fs; std::vector<MTLPixelFormat> color; bool depth=false,blend=false; int locked=-1; bool leafy=false; };      // locked = a picture this pipeline leaves alone
    id<MTLRenderPipelineState> newRenderPipelineState(const Pipe&p); id<MTLComputePipelineState> newComputePipelineState(const char*name);
    void compile(const std::string&root,const std::vector<Pipe>&p,const std::vector<const char*>&compute);              // all shaders at once, on all cores; the results are kept in assets/cache/shaders
    void*native(); std::string name; };
id<MTLDevice> MTLCreateSystemDefaultDevice();
// In place of MetalFX: puts the frames of the last moments together into one sharp picture (win/shaders/upscale.hlsl)
struct MTLFXTemporalScaler {
    id<MTLTexture> colorTexture,depthTexture,motionTexture,historyTexture,outputTexture; int inputContentWidth=0,inputContentHeight=0; float jitterOffsetX=0,jitterOffsetY=0; bool reset=false; id<MTLComputePipelineState> pipe; id<MTLTexture> know[2]; int turn=0; void encodeToCommandBuffer(const id<MTLCommandBuffer>&cb); };

// ---- for the window
struct Screen { void*chain=nullptr; id<MTLTexture> back; int w=0,h=0; bool tear=false; void open(void*hwnd); void size(int w,int h); void show(int beats); };
double lastFrameMs();                                                                       // how long the graphics chip worked on the newest frame it has finished
void stampsPrint(); extern bool stampsOn;                                                   // PROFILE=1: every part of a frame

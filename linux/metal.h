// A small Metal for Linux. The game talks to these classes with Metal's own words (command buffers, encoders, setBytes ...); metal.cpp says the same to Vulkan.
// Only what this game needs is here. The shaders are in linux/shaders. The author's Windows version does the same with Direct3D, and src/ is written so that both fit.
#pragma once
#include <cstdint>
#include <memory>
#include <string>
#include <vector>
template<class T> using id=std::shared_ptr<T>;

enum MTLPixelFormat { MTLPixelFormatInvalid, MTLPixelFormatR8Unorm, MTLPixelFormatRGBA8Unorm, MTLPixelFormatRGBA8Unorm_sRGB, MTLPixelFormatBGRA8Unorm_sRGB, MTLPixelFormatRGBA16Float, MTLPixelFormatRG16Float, MTLPixelFormatRG11B10Float, MTLPixelFormatDepth32Float, MTLPixelFormatR16Unorm, MTLPixelFormatR16Float, MTLPixelFormatRG16Snorm, MTLPixelFormatRGB9E5Float };
enum MTLLoadAction { MTLLoadActionDontCare, MTLLoadActionLoad, MTLLoadActionClear };
enum MTLPrimitiveType { MTLPrimitiveTypeTriangle, MTLPrimitiveTypeTriangleStrip };
enum MTLIndexType { MTLIndexTypeUInt32 };
struct MTLSize { int width,height,depth; };
inline MTLSize MTLSizeMake(int w,int h,int d){ return {w,h,d}; }
[[noreturn]] void die(const std::string&what);

struct MTLTexture {
    int width=0,height=0,arrayLength=1,mips=1; MTLPixelFormat format=MTLPixelFormatInvalid; struct Impl; std::unique_ptr<Impl> d; MTLTexture(); ~MTLTexture();
    void replaceRegion(int x,int y,int w,int h,int slice,const void*px,int row);            // new dots for a part of the biggest level
    void getBytes(void*px,int row);                                                         // the whole picture back to the processor (waits for the graphics chip)
};
// Buffers lie in memory that the processor and the graphics chip both see. BufferDynamic: `contents` may be written, by somebody who knows that no frame still reads it
enum { BufferIndex=1, BufferDynamic=2, BufferRW=4, BufferRaw=8, BufferIndirect=16 };        // only BufferDynamic makes a difference here; the others are what src/ says to Direct3D
struct MTLBuffer {
    size_t length=0; void*contents=nullptr; struct Impl; std::unique_ptr<Impl> d; MTLBuffer(); ~MTLBuffer();
    void readBack(void*to,size_t bytes);                                                    // waits for the graphics chip
};
struct MTLRenderPipelineState { struct Impl; std::unique_ptr<Impl> d; MTLRenderPipelineState(); ~MTLRenderPipelineState(); };
struct MTLComputePipelineState { struct Impl; std::unique_ptr<Impl> d; MTLComputePipelineState(); ~MTLComputePipelineState(); };
struct MTLDepthStencilState {};                                                             // there is only one: nearer or equal wins (the depth picture holds 1 near, 0 far)
struct MTLLibrary {}; struct MTLCounterSampleBuffer {};

struct MTLRenderPassDescriptor {
    struct Attachment { id<MTLTexture> texture; int slice=0; MTLLoadAction loadAction=MTLLoadActionDontCare; float clearColor[4]={}; float clearDepth=0; };
    Attachment colorAttachments[5], depthAttachment; std::string name;
    int width=0,height=0;                                                                   // the part of the pictures that is drawn to; 0 = all
    bool alone=false; };                                                                    // true: it reads nothing the pass right before it has made, so the two may overlap
struct MTLCommandBuffer;
struct MTLRenderCommandEncoder {
    void setRenderPipelineState(const id<MTLRenderPipelineState>&p); void setDepthBias(float bias,float slope,float clamp);
    void setVertexBytes(const void*p,size_t n,int at); void setFragmentBytes(const void*p,size_t n,int at); void setBytes(const void*p,size_t n,int at);      // setBytes: the same for both
    void setVertexBuffer(const id<MTLBuffer>&b,size_t offset,int at); void setFragmentBuffer(const id<MTLBuffer>&b,size_t offset,int at); void setVertexTexture(const id<MTLTexture>&t,int at); void setFragmentTexture(const id<MTLTexture>&t,int at);
    void drawPrimitives(MTLPrimitiveType t,int start,int count,int instances=1); void drawPrimitives(MTLPrimitiveType t,const id<MTLBuffer>&args,size_t offset);
    void drawIndexedPrimitives(MTLPrimitiveType t,int count,MTLIndexType it,const id<MTLBuffer>&ib,size_t offset,int instances=1); void drawIndexedPrimitives(MTLPrimitiveType t,MTLIndexType it,const id<MTLBuffer>&ib,size_t offset,const id<MTLBuffer>&args,size_t argOffset);
    void endEncoding(); MTLCommandBuffer*c=nullptr; int part=-1; };
struct MTLComputeCommandEncoder {
    void setComputePipelineState(const id<MTLComputePipelineState>&p); void setBytes(const void*p,size_t n,int at); void setBuffer(const id<MTLBuffer>&b,size_t offset,int at);
    void setTexture(const id<MTLTexture>&t,int at); void setImage(const id<MTLTexture>&t,int at,int level=0);          // setTexture: to look at; setImage: to write one size of it
    void dispatchThreads(MTLSize n,MTLSize group); void wait();                             // wait: what follows needs what the dispatches so far have written
    void endEncoding(); MTLCommandBuffer*c=nullptr; int part=-1; };
struct MTLBlitCommandEncoder {
    void clearBuffer(const id<MTLBuffer>&b); void generateMipmapsForTexture(const id<MTLTexture>&t); void copyFromTexture(const id<MTLTexture>&from,int slice,int level,const id<MTLTexture>&to,int toSlice,int toLevel); void endEncoding(){} MTLCommandBuffer*c=nullptr; };
// Every thread may fill command buffers of its own at the same time. They reach the graphics chip in the order of their commits
struct MTLCommandBuffer {
    MTLCommandBuffer(); ~MTLCommandBuffer(); MTLCommandBuffer(const MTLCommandBuffer&)=delete; MTLCommandBuffer&operator=(const MTLCommandBuffer&)=delete;
    id<MTLRenderCommandEncoder> renderCommandEncoderWithDescriptor(const MTLRenderPassDescriptor&r); id<MTLComputeCommandEncoder> computeCommandEncoder(const char*name=nullptr); id<MTLBlitCommandEncoder> blitCommandEncoder(); void commit(); void waitUntilCompleted();
    double gpuMs() const { return ms; }                                                     // after waitUntilCompleted
    struct Impl; std::unique_ptr<Impl> d; double ms=0; };
struct MTLCommandQueue { id<MTLCommandBuffer> commandBuffer(){ return std::make_shared<MTLCommandBuffer>(); } };
struct MTLDevice {
    id<MTLCommandQueue> newCommandQueue(){ return std::make_shared<MTLCommandQueue>(); }
    id<MTLTexture> newTexture(MTLPixelFormat f,int w,int h,bool write=false,int layers=1,int mips=1);                  // empty: drawn or calculated later
    id<MTLTexture> newTexture(MTLPixelFormat f,int w,int h,const void*px,int row,int mips);                            // from memory; the chip makes the smaller sizes. mips: 0 = all of them
    id<MTLBuffer> newBuffer(const void*p,size_t bytes,int stride,int kind=0);
    struct Pipe { const char*vs,*fs; std::vector<MTLPixelFormat> color; bool depth=false,blend=false; int locked=-1; bool leafy=false, clampDepth=false, lines=false; };      // locked = a picture this pipeline leaves alone; clampDepth = things in front of the light still cast shadows; lines = only the edges of the triangles
    struct WantPipe { id<MTLRenderPipelineState>*to; Pipe p; }; struct WantKernel { id<MTLComputePipelineState>*to; const char*name; };
    void build(const std::string&cache,const std::vector<WantPipe>&p,const std::vector<WantKernel>&k);                 // all at once, on all cores; the driver's results are kept in the file `cache`
    std::string name; };
id<MTLDevice> MTLCreateSystemDefaultDevice();
// In place of MetalFX: puts the frames of the last moments together into one sharp picture (linux/shaders/upscale.glsl)
struct MTLFXTemporalScaler {
    id<MTLTexture> colorTexture,depthTexture,motionTexture,historyTexture,outputTexture; int inputContentWidth=0,inputContentHeight=0; float jitterOffsetX=0,jitterOffsetY=0; bool reset=false; id<MTLComputePipelineState> pipe; id<MTLTexture> know[2]; int turn=0; void encodeToCommandBuffer(const id<MTLCommandBuffer>&cb); };

// ---- for the window
struct SDL_Window;
struct Screen {
    id<MTLTexture> back; int w=0,h=0; void open(SDL_Window*win); void size(int w,int h,bool vsync);
    bool begin();                                                                           // waits until the frame before the last one is done and takes the next picture of the window; false: the window has changed, call size and try again
    bool show(const id<MTLCommandBuffer>&cb);                                               // hands the frame over; false: call size before the next one
    std::vector<uint8_t>*keep=nullptr;                                                      // tests: the next show() puts a copy of what the window gets in here (BGRA)
    void close(); struct Impl; std::unique_ptr<Impl> d; Screen(); ~Screen(); };
void windowNeeds(const char*const*extensions,unsigned n);                                   // before the device is made: what the window system asks of Vulkan
double lastFrameMs();                                                                       // how long the graphics chip worked on the newest frame of the window it has finished
int validationErrors();                                                                     // VALIDATE=1: what the Vulkan validation layer has complained about so far; -1 = it is not there
void stampsPrint();                                                                         // PROFILE=1: every part of a frame
void graphicsDone();                                                                        // waits for the chip and saves what the driver has learned

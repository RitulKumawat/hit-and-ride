#include "renderer.h"
#include "math.h"
#include <fstream>
#include <sstream>
static std::string slurp(const std::string&p){ std::ifstream f(p); std::stringstream s; s<<f.rdbuf(); return s.str(); }
void Renderer::init(const std::string&root,int w,int h){
    W=w;H=h; dev=MTLCreateSystemDefaultDevice(); q=[dev newCommandQueue]; NSError*e=nil;
    std::string src=slurp(root+"/src/shared.h")+"\n"+slurp(root+"/src/shaders.metal");
    id<MTLLibrary> lib=[dev newLibraryWithSource:@(src.c_str()) options:nil error:&e];
    if(!lib){ fprintf(stderr,"%s\n",e.localizedDescription.UTF8String); exit(1); }
    auto pipe=[&](NSString*vs,NSString*fs){ MTLRenderPipelineDescriptor*d=[MTLRenderPipelineDescriptor new];
        d.vertexFunction=[lib newFunctionWithName:vs]; d.fragmentFunction=[lib newFunctionWithName:fs];
        d.colorAttachments[0].pixelFormat=MTLPixelFormatBGRA8Unorm_sRGB; d.depthAttachmentPixelFormat=MTLPixelFormatDepth32Float; NSError*er=nil;
        id<MTLRenderPipelineState> p=[dev newRenderPipelineStateWithDescriptor:d error:&er]; if(!p){ fprintf(stderr,"%s\n",er.localizedDescription.UTF8String); exit(1);} return p; };
    box=pipe(@"box_vs",@"basic_fs"); ground=pipe(@"ground_vs",@"basic_fs");
    MTLDepthStencilDescriptor*dd=[MTLDepthStencilDescriptor new]; dd.depthCompareFunction=MTLCompareFunctionGreater; dd.depthWriteEnabled=YES; ds=[dev newDepthStencilStateWithDescriptor:dd];
    MTLTextureDescriptor*td=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatDepth32Float width:W height:H mipmapped:NO]; td.usage=MTLTextureUsageRenderTarget; td.storageMode=MTLStorageModePrivate; depth=[dev newTextureWithDescriptor:td];
}
void Renderer::render(const Game&g,const Camera&c,id<MTLTexture> out,id<MTLCommandBuffer> cb){
    Frame f; f.viewProj=matrix_multiply(perspective(c.fov,float(W)/H,.1f),lookAt(c.eye,c.at,c.roll)); f.eye=make_float4(c.eye,g.t); f.sun=make_float4(normalize(float3{.5,.6,.3}),0);
    MTLRenderPassDescriptor*rp=[MTLRenderPassDescriptor new]; rp.colorAttachments[0].texture=out; rp.colorAttachments[0].loadAction=MTLLoadActionClear; rp.colorAttachments[0].clearColor=MTLClearColorMake(.70,.76,.82,1); rp.colorAttachments[0].storeAction=MTLStoreActionStore;
    rp.depthAttachment.texture=depth; rp.depthAttachment.clearDepth=0; rp.depthAttachment.loadAction=MTLLoadActionClear;
    id<MTLRenderCommandEncoder> e=[cb renderCommandEncoderWithDescriptor:rp]; [e setDepthStencilState:ds];
    [e setVertexBytes:&f length:sizeof f atIndex:0]; [e setFragmentBytes:&f length:sizeof f atIndex:0];
    [e setRenderPipelineState:ground]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
    [e setRenderPipelineState:box]; const Bike&b=g.p;
    float4x4 root=matrix_multiply(translate(v3(b.x,b.y,b.z)),matrix_multiply(rot(b.yaw,v3(0,1,0)),matrix_multiply(rot(-b.lean,v3(0,0,1)),rot(b.pitch,v3(1,0,0)))));
    auto cube=[&](float3 p,float3 s,float3 col,float spin=0){ Draw d{matrix_multiply(root,matrix_multiply(translate(p),matrix_multiply(rot(spin,v3(1,0,0)),scaling(s)))),make_float4(col,1)}; [e setVertexBytes:&d length:sizeof d atIndex:1]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:36]; };
    cube(v3(0,.7f,0),v3(.35f,.45f,1.3f),v3(.5f,.5f,.5f)); cube(v3(0,.31f,.72f),v3(.12f,.5f,.5f),v3(.12f,.12f,.12f),b.wheel); cube(v3(0,.31f,-.72f),v3(.16f,.5f,.5f),v3(.12f,.12f,.12f),b.wheel);
    cube(v3(0,1.25f,-.15f),v3(.42f,.65f,.3f),v3(.62f,.62f,.62f)); cube(v3(0,1.72f,-.02f),v3(.26f,.28f,.28f),v3(.7f,.7f,.7f));
    [e endEncoding];
}

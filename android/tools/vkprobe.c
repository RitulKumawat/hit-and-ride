// Prints what the game needs from a phone's Vulkan driver. Build and run: android/tools/vkprobe.sh
#include <vulkan/vulkan.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int main(void){
    VkApplicationInfo a={VK_STRUCTURE_TYPE_APPLICATION_INFO,0,0,0,0,0,VK_API_VERSION_1_1};
    VkInstanceCreateInfo ic={VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO,0,0,&a}; VkInstance I;
    if(vkCreateInstance(&ic,0,&I)){ puts("no instance"); return 1; }
    uint32_t n=1; VkPhysicalDevice P; vkEnumeratePhysicalDevices(I,&n,&P);
    VkPhysicalDeviceProperties p; vkGetPhysicalDeviceProperties(P,&p);
    VkPhysicalDeviceLimits*l=&p.limits;
    printf("%s api %u.%u.%u\npush %u sampled/stage %u storageImg/stage %u samplers/stage %u\n",p.deviceName,VK_VERSION_MAJOR(p.apiVersion),VK_VERSION_MINOR(p.apiVersion),VK_VERSION_PATCH(p.apiVersion),
        l->maxPushConstantsSize,l->maxPerStageDescriptorSampledImages,l->maxPerStageDescriptorStorageImages,l->maxPerStageDescriptorSamplers);
    VkPhysicalDeviceUniformBufferStandardLayoutFeatures u={VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_UNIFORM_BUFFER_STANDARD_LAYOUT_FEATURES};
#define F(T,v,S,next) VkPhysicalDevice##T v={VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_##S,next};
    F(BufferDeviceAddressFeatures,bda,BUFFER_DEVICE_ADDRESS_FEATURES,0)
    F(ScalarBlockLayoutFeatures,sc,SCALAR_BLOCK_LAYOUT_FEATURES,&bda)
    F(TimelineSemaphoreFeatures,ts,TIMELINE_SEMAPHORE_FEATURES,&sc)
    F(HostQueryResetFeatures,hq,HOST_QUERY_RESET_FEATURES,&ts)
    F(DescriptorIndexingFeatures,di,DESCRIPTOR_INDEXING_FEATURES,&hq)
    F(Synchronization2Features,s2,SYNCHRONIZATION_2_FEATURES,&di)
    F(DynamicRenderingFeatures,dr,DYNAMIC_RENDERING_FEATURES,&s2)
    F(Maintenance4Features,m4,MAINTENANCE_4_FEATURES,&dr)
    F(ShaderDemoteToHelperInvocationFeatures,dm,SHADER_DEMOTE_TO_HELPER_INVOCATION_FEATURES,&m4)
    VkPhysicalDeviceFeatures2 f={VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2,&dm}; vkGetPhysicalDeviceFeatures2(P,&f);
#define P_(s,x) printf("%d %s\n",s.x,#x);
    P_(f.features,samplerAnisotropy) P_(f.features,depthClamp) P_(f.features,depthBiasClamp) P_(f.features,fillModeNonSolid) P_(f.features,shaderClipDistance) P_(f.features,independentBlend)
    P_(f.features,shaderStorageImageWriteWithoutFormat) P_(f.features,shaderSampledImageArrayDynamicIndexing) P_(f.features,shaderStorageImageArrayDynamicIndexing) P_(f.features,textureCompressionASTC_LDR)
    P_(bda,bufferDeviceAddress) P_(sc,scalarBlockLayout) P_(ts,timelineSemaphore) P_(hq,hostQueryReset) P_(di,runtimeDescriptorArray) P_(di,descriptorBindingPartiallyBound)
    P_(di,descriptorBindingUpdateUnusedWhilePending) P_(di,descriptorBindingSampledImageUpdateAfterBind) P_(di,descriptorBindingStorageImageUpdateAfterBind)
    P_(s2,synchronization2) P_(dr,dynamicRendering) P_(m4,maintenance4) P_(dm,shaderDemoteToHelperInvocation)
    vkEnumerateDeviceExtensionProperties(P,0,&n,0); VkExtensionProperties*e=malloc(n*sizeof*e); vkEnumerateDeviceExtensionProperties(P,0,&n,e);
    for(uint32_t i=0;i<n;i++) puts(e[i].extensionName);
    VkFormat fm[]={9,37,43,50,97,83,122,126,70,76,77,123};
    for(int i=0;i<12;i++){ VkFormatProperties q; vkGetPhysicalDeviceFormatProperties(P,fm[i],&q); printf("format %d optimal %x\n",fm[i],q.optimalTilingFeatures); }
    return 0;
}

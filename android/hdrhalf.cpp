// hdrhalf in.hdr out.hdr: a sky of half the width and height (the 8k ones need more memory than a phone likes to give)
#include <cstdio>
#include <vector>
#define STB_IMAGE_IMPLEMENTATION
#include "../third_party/stb_image.h"
#define STB_IMAGE_WRITE_IMPLEMENTATION
#include "../third_party/stb_image_write.h"
int main(int argc,char**argv){
    int w,h,c; float*p=argc==3?stbi_loadf(argv[1],&w,&h,&c,3):nullptr; if(!p) return 1;
    std::vector<float> o(size_t(w/2)*(h/2)*3);
    for(int y=0;y<h/2;y++) for(int x=0;x<w/2;x++) for(int k=0;k<3;k++){ const float*a=p+(size_t(y*2)*w+x*2)*3+k; o[(size_t(y)*(w/2)+x)*3+k]=(a[0]+a[3]+a[size_t(w)*3]+a[size_t(w)*3+3])/4; }
    return !stbi_write_hdr(argv[2],w/2,h/2,3,o.data());
}

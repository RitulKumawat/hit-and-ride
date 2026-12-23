// Painting on the processor: letters, lines, filled shapes and soft glows. Used for the signs, the neon, the names on the suits, the menu letters and the logo.
// (On a Mac this is CoreText and CoreGraphics.) The outlines of the letters come from DirectWrite, the rest is done here. y points down.
#pragma once
#include <cstdint>
#include <string>
#include <vector>
struct Pt { float x,y; };
struct Path { std::vector<std::vector<Pt>> line; Path(){} Path(std::initializer_list<Pt> p):line{std::vector<Pt>(p)}{} Path moved(float sx,float sy,float dx,float dy) const; void bounds(Pt&lo,Pt&hi) const; };
struct Word { Path path; float wide=0; };                                                   // starts at 0,0 = left end of the line the letters stand on
Word setType(const std::string&fontFile,const std::string&text,float size,float gap=0);      // gap = how much wider (or narrower) a space is
Word oneLetter(const std::string&fontFile,uint32_t ch,float size);
struct Ink { int x=0,y=0,w=0,h=0; std::vector<float> a; };                                  // how much of every dot is covered
struct Area { int x0,y0,x1,y1; };
Ink filled(const Path&p,Area in,int fine=8); Ink stroked(const Path&p,float width,bool closed,Area in); Ink blurred(const Ink&i,float sigma,Area in);
struct Canvas {                                                                              // colours as on the screen (sRGB), ready mixed with their opacity
    int W,H; Area clip; std::vector<float> px; Canvas(int w,int h):W(w),H(h),clip{0,0,w,h},px(size_t(w)*h*4,0){}
    void put(const Ink&i,uint32_t rgb,float a=1); void rect(uint32_t rgb,float x,float y,float w,float h,float a=1); void fill(const Path&p,uint32_t rgb,float a=1){ put(filled(p,clip),rgb,a); } void stroke(const Path&p,float width,bool closed,uint32_t rgb,float a=1){ put(stroked(p,width,closed,clip),rgb,a); }
    void glowFrame(float x,float y,float w,float h,float width,float glow,uint32_t rgb); std::vector<uint8_t> bytes() const; };

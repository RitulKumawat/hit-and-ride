// What only Android needs: unpacking the game's files and playing by touch (android/android.cpp)
#pragma once
#include <string>
#include "../linux/pad.h"
struct UI;
std::string androidStart(int argc,char**argv);          // the folder of the game; empty: it cannot be unpacked
void touchDraw(UI&u,int page);                          // Game::Page
void touchRead(PadState&o);                             // adds what the fingers do to what a controller does

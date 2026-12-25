// What a PlayStation controller sends and understands (linux/padtest.cpp uses these, too)
#pragma once
#include "../src/pad.h"
struct PadLine { int file=-1, kind=0; bool wireless=false; };          // an open controller
extern bool (*padFind)(PadLine&);                             // looks for one; the test puts its own in here
int padTouch(const float*l,const float*r,uint8_t count,uint8_t seq,uint8_t*out);      // 32 moments of touch as one report for a DualSense on Bluetooth; returns its length
int padState(int kind,bool wireless,int count,const Triggers&t,uint32_t light,float big,float small,bool first,uint8_t*out);      // triggers, light and, where there is no better way, the motors
bool padMotion(int16_t*accel);                                // what its motion sensor says (tests)
bool padParse(int kind,const uint8_t*r,int n,PadState&o);     // one report of a PlayStation controller; false: not one we know
int padReport(int kind,bool wireless,float big,float small,int count,uint8_t*out);      // the report that makes it shake; returns its length

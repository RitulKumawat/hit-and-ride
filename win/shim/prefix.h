// Included in front of every file of the Windows version: the few things of macOS that Windows does not have, or calls differently.
#pragma once
#ifndef _USE_MATH_DEFINES
#define _USE_MATH_DEFINES
#endif
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <memory>
#include <sstream>
#include <string>
#include <vector>
#include <direct.h>
#include <sys/stat.h>
#define nil nullptr
inline int mkdir(const char*p,int){ return _mkdir(p); }
uint32_t arc4random();
int win_rename(const char*from,const char*to);                 // also over a file that is already there
#define rename win_rename
// files that live in memory (ride.h, tv.mm)
FILE*open_memstream(char**p,size_t*n); FILE*fmemopen(void*p,size_t n,const char*mode); int win_fclose(FILE*f); int win_fflush(FILE*f);
#define fclose win_fclose
#define fflush win_fflush
FILE*win_fopen(const char*name,const char*mode);               // the same as fopen; FILES=list.txt writes down what is read, which is how win/pack.py knows what belongs into the setup file
#define fopen win_fopen

// ---- Grand Central Dispatch: blocks on worker threads. The blocks themselves (the ^ ) are clang's
struct WinQueue; typedef WinQueue*dispatch_queue_t; typedef void(^dispatch_block_t)(void);
enum { QOS_CLASS_USER_INITIATED=0, QOS_CLASS_UTILITY=0 };
dispatch_queue_t dispatch_get_global_queue(int,int); dispatch_queue_t dispatch_get_main_queue();
void dispatch_apply(size_t n,dispatch_queue_t q,void(^f)(size_t)); void dispatch_async(dispatch_queue_t q,dispatch_block_t f);
inline int pthread_set_qos_class_self_np(int,int){ return 0; }
void win_main_queue();                                          // the window calls this once a frame: runs what was sent to the main queue

// Included in front of every file of the Linux version: the few things of macOS that Linux does not have, or calls differently.
#pragma once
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
#include <sys/stat.h>
#define nil nullptr
#include <dispatch/dispatch.h>
inline int pthread_set_qos_class_self_np(int,int){ return 0; }          // the worker threads are made with a lower priority already, see linux/system.cpp

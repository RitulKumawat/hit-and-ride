// The part of Apple's Grand Central Dispatch the game uses: blocks on worker threads (linux/system.cpp). The blocks themselves (the ^ ) are clang's
#pragma once
#include <cstddef>
struct Queue; typedef Queue*dispatch_queue_t; typedef void(^dispatch_block_t)(void);
enum { QOS_CLASS_USER_INITIATED=0, QOS_CLASS_UTILITY=0 };
dispatch_queue_t dispatch_get_global_queue(int,int); dispatch_queue_t dispatch_get_main_queue();
void dispatch_apply(size_t n,dispatch_queue_t q,void(^f)(size_t)); void dispatch_async(dispatch_queue_t q,dispatch_block_t f);
void runMainQueue();                                             // the window calls this once a frame: runs what was sent to the main queue

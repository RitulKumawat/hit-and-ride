// What macOS gives the game for free: blocks, worker threads, compression.
#include <atomic>
#include <condition_variable>
#include <deque>
#include <mutex>
#include <thread>
#include <sys/resource.h>
#include <unistd.h>
#include <zstd.h>
#include "compression.h"

// ================================================================ blocks: what clang expects from the system. A block starts on the stack and moves to the heap when somebody keeps it
extern "C" {
void*_NSConcreteStackBlock[32]={}; void*_NSConcreteGlobalBlock[32]={}; void*_NSConcreteMallocBlock[32]={};
struct BlockDesc { unsigned long reserved, size; void(*copy)(void*,const void*); void(*dispose)(const void*); };
struct Block { void*isa; std::atomic<int> flags; int reserved; void(*invoke)(void); BlockDesc*desc; };
enum { HAS_COPY=1<<25, GLOBAL=1<<28, ON_HEAP=1<<24, IS_BLOCK=7 };
void*_Block_copy(const void*p){ if(!p) return nullptr; auto*b=(Block*)p; const int f=b->flags; if(f&ON_HEAP){ b->flags+=2; return b; } if(f&GLOBAL) return b; auto*n=(Block*)malloc(b->desc->size); if(!n) abort(); memcpy((void*)n,(const void*)b,b->desc->size); n->isa=_NSConcreteMallocBlock; n->flags=(f&~0xffff)|ON_HEAP|2; if(f&HAS_COPY) b->desc->copy(n,b); return n; }
void _Block_release(const void*p){ if(!p) return; auto*b=(Block*)p; const int f=b->flags; if((f&GLOBAL)||!(f&ON_HEAP)) return; if(((b->flags-=2)&0xffff)==0){ if(f&HAS_COPY) b->desc->dispose(b); free(b); } }
void _Block_object_assign(void*to,const void*from,const int what){ *(void**)to=(what&IS_BLOCK)==IS_BLOCK?_Block_copy(from):(void*)from; }
void _Block_object_dispose(const void*p,const int what){ if((what&IS_BLOCK)==IS_BLOCK) _Block_release(p); }
}

// ================================================================ worker threads
struct Queue { std::mutex m; std::deque<dispatch_block_t> todo; };
static Queue work_, main_;
dispatch_queue_t dispatch_get_global_queue(int,int){ return &work_; }
dispatch_queue_t dispatch_get_main_queue(){ return &main_; }
static void behind(){ setpriority(PRIO_PROCESS,id_t(gettid()),5); }          // on Linux this is meant for one thread: the picture and the sound go first
// n pieces of work, shared by all cores; the caller helps. Every call brings its own threads, so calls inside calls cannot wait for each other for ever
void dispatch_apply(size_t n,dispatch_queue_t,void(^f)(size_t)){
    if(!n) return; static const size_t cores=std::max(2u,std::thread::hardware_concurrency()); static thread_local int deep=0; const size_t k=deep?1:std::min(n,cores); std::atomic<size_t> next{0}; auto run=[&]{ deep++; for(size_t i;(i=next++)<n;) f(i); deep--; };
    std::vector<std::thread> t; for(size_t i=1;i<k;i++) t.emplace_back([&]{ behind(); run(); }); run(); for(auto&x:t) x.join(); }
void dispatch_async(dispatch_queue_t q,dispatch_block_t f){ auto b=(dispatch_block_t)_Block_copy((const void*)f); if(q==&main_){ std::lock_guard<std::mutex> l(q->m); q->todo.push_back(b); return; } std::thread([b]{ behind(); b(); _Block_release((const void*)b); }).detach(); }
void runMainQueue(){ for(;;){ dispatch_block_t b; { std::lock_guard<std::mutex> l(main_.m); if(main_.todo.empty()) return; b=main_.todo.front(); main_.todo.pop_front(); } b(); _Block_release((const void*)b); } }

// ================================================================ compression
size_t compression_encode_buffer(uint8_t*to,size_t room,const uint8_t*from,size_t n,void*,int){ const size_t k=ZSTD_compress(to,room,from,n,3); return ZSTD_isError(k)?0:k; }
size_t compression_decode_buffer(uint8_t*to,size_t room,const uint8_t*from,size_t n,void*,int){ const size_t k=ZSTD_decompress(to,room,from,n); return ZSTD_isError(k)?0:k; }

// What macOS gives the game for free: worker threads, blocks, files in memory, compression.
#include <atomic>
#include <condition_variable>
#include <deque>
#include <functional>
#include <map>
#include <mutex>
#include <thread>
#include "compression.h"
#undef rename
#undef fclose
#undef fflush
#undef _WIN32_WINNT
#define _WIN32_WINNT 0x0A00
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <compressapi.h>
#include <io.h>

uint32_t arc4random(){ static std::mutex m; std::lock_guard<std::mutex> l(m); static uint64_t s=0; if(!s){ LARGE_INTEGER q; QueryPerformanceCounter(&q); s=uint64_t(q.QuadPart)^(uint64_t(GetCurrentProcessId())<<32)^GetTickCount64(); } s+=0x9E3779B97F4A7C15ull; uint64_t z=s; z=(z^(z>>30))*0xBF58476D1CE4E5B9ull; z=(z^(z>>27))*0x94D049BB133111EBull; return uint32_t((z^(z>>31))>>16); }
#undef fopen
FILE*win_fopen(const char*n,const char*m){ FILE*f=fopen(n,m); static const char*const list=getenv("FILES"); if(f&&list&&*m=='r'){ static std::mutex l; std::lock_guard<std::mutex> g(l); if(FILE*o=fopen(list,"ab")){ fprintf(o,"%s\n",n); fclose(o); } } return f; }
int win_rename(const char*a,const char*b){ return MoveFileExA(a,b,MOVEFILE_REPLACE_EXISTING)?0:-1; }

// ================================================================ blocks: what clang expects from the system. A block starts on the stack and moves to the heap when somebody keeps it
extern "C" {
void*_NSConcreteStackBlock[32]={}; void*_NSConcreteGlobalBlock[32]={}; void*_NSConcreteMallocBlock[32]={};
struct BlockDesc { unsigned long reserved, size; void(*copy)(void*,const void*); void(*dispose)(const void*); };
struct Block { void*isa; std::atomic<int> flags; int reserved; void(*invoke)(void); BlockDesc*desc; };
enum { HAS_COPY=1<<25, GLOBAL=1<<28, ON_HEAP=1<<24, IS_OBJECT=3, IS_BLOCK=7 };
void*_Block_copy(const void*p){ if(!p) return nullptr; auto*b=(Block*)p; const int f=b->flags; if(f&ON_HEAP){ b->flags+=2; return b; } if(f&GLOBAL) return b; auto*n=(Block*)malloc(b->desc->size); memcpy((void*)n,(const void*)b,b->desc->size); n->isa=_NSConcreteMallocBlock; n->flags=(f&~0xffff)|ON_HEAP|2; if(f&HAS_COPY) b->desc->copy(n,b); return n; }
void _Block_release(const void*p){ if(!p) return; auto*b=(Block*)p; const int f=b->flags; if((f&GLOBAL)||!(f&ON_HEAP)) return; if(((b->flags-=2)&0xffff)==0){ if(f&HAS_COPY) b->desc->dispose(b); free(b); } }
void _Block_object_assign(void*to,const void*from,const int what){ *(void**)to=(what&IS_BLOCK)==IS_BLOCK?_Block_copy(from):(void*)from; }
void _Block_object_dispose(const void*p,const int what){ if((what&IS_BLOCK)==IS_BLOCK) _Block_release(p); }
}

// ================================================================ worker threads
struct WinQueue { std::mutex m; std::condition_variable cv; std::deque<dispatch_block_t> todo; };
static WinQueue work_, main_;
dispatch_queue_t dispatch_get_global_queue(int,int){ return &work_; } dispatch_queue_t dispatch_get_main_queue(){ return &main_; }
static int cores(){ static const int n=std::max(2,int(std::thread::hardware_concurrency())); return n; }
// n pieces of work, shared by all cores; the caller helps. Every call brings its own threads, so calls inside calls cannot wait for each other for ever
void dispatch_apply(size_t n,dispatch_queue_t,void(^f)(size_t)){
    if(!n) return; static thread_local int deep=0; const int k=deep?1:int(std::min<size_t>(n,size_t(cores()))); std::atomic<size_t> next{0}; auto run=[&]{ deep++; for(size_t i;(i=next++)<n;) f(i); deep--; };
    std::vector<std::thread> t; for(int i=1;i<k;i++) t.emplace_back([&]{ SetThreadPriority(GetCurrentThread(),THREAD_PRIORITY_BELOW_NORMAL); run(); }); run(); for(auto&x:t) x.join(); }
void dispatch_async(dispatch_queue_t q,dispatch_block_t f){ auto b=(dispatch_block_t)_Block_copy((const void*)f); if(q==&main_){ std::lock_guard<std::mutex> l(q->m); q->todo.push_back(b); return; } std::thread([b]{ SetThreadPriority(GetCurrentThread(),THREAD_PRIORITY_BELOW_NORMAL); b(); _Block_release((const void*)b); }).detach(); }
void win_main_queue(){ for(;;){ dispatch_block_t b; { std::lock_guard<std::mutex> l(main_.m); if(main_.todo.empty()) return; b=main_.todo.front(); main_.todo.pop_front(); } b(); _Block_release((const void*)b); } }

// ================================================================ files in memory: a temporary file that Windows keeps in its cache; what was written is handed over at every flush, as on a Mac
struct Mem { char**p; size_t*n; size_t have; };
static std::map<FILE*,Mem> mems; static std::mutex memM;
static FILE*temp(){ char dir[MAX_PATH],f[MAX_PATH]; if(!GetTempPathA(sizeof dir,dir)||!GetTempFileNameA(dir,"har",0,f)) return nullptr; return fopen(f,"w+bTD"); }          // T, D: stays in memory if it can, gone when closed
FILE*open_memstream(char**p,size_t*n){ FILE*f=temp(); if(!f) return nullptr; *p=(char*)calloc(1,1); *n=0; std::lock_guard<std::mutex> l(memM); mems[f]={p,n,0}; return f; }
FILE*fmemopen(void*p,size_t n,const char*){ FILE*f=temp(); if(!f) return nullptr; if(fwrite(p,1,n,f)!=n){ fclose(f); return nullptr; } rewind(f); return f; }
static void hand(FILE*f,Mem&m){ fflush(f); const long end=ftell(f); if(size_t(end)<=m.have) return; const size_t add=size_t(end)-m.have; char*q=(char*)realloc(*m.p,size_t(end)+1); if(!q) return; *m.p=q; fseek(f,long(m.have),SEEK_SET); const size_t got=fread(q+m.have,1,add,f); fseek(f,end,SEEK_SET); m.have+=got; q[m.have]=0; *m.n=m.have; }
int win_fflush(FILE*f){ { std::lock_guard<std::mutex> l(memM); auto i=mems.find(f); if(i!=mems.end()){ hand(f,i->second); return 0; } } return fflush(f); }
int win_fclose(FILE*f){ { std::lock_guard<std::mutex> l(memM); auto i=mems.find(f); if(i!=mems.end()){ hand(f,i->second); mems.erase(i); } } return fclose(f); }

// ================================================================ compression (part of Windows since version 8)
size_t compression_encode_buffer(uint8_t*to,size_t room,const uint8_t*from,size_t n,void*,int){ COMPRESSOR_HANDLE h; if(!CreateCompressor(COMPRESS_ALGORITHM_XPRESS_HUFF,nullptr,&h)) return 0; SIZE_T k=0; const bool ok=Compress(h,(void*)from,n,to,room,&k); CloseCompressor(h); return ok?size_t(k):0; }
size_t compression_decode_buffer(uint8_t*to,size_t room,const uint8_t*from,size_t n,void*,int){ DECOMPRESSOR_HANDLE h; if(!CreateDecompressor(COMPRESS_ALGORITHM_XPRESS_HUFF,nullptr,&h)) return 0; SIZE_T k=0; const bool ok=Decompress(h,(void*)from,n,to,room,&k); CloseDecompressor(h); return ok?size_t(k):0; }

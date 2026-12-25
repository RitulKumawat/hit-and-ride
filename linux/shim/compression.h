// Apple's <compression.h>, done by zstd. Rides saved on a Mac or on Windows use other methods and cannot be read here, or the other way round.
#pragma once
#include <cstddef>
#include <cstdint>
enum { COMPRESSION_LZFSE=0 };
size_t compression_encode_buffer(uint8_t*to,size_t room,const uint8_t*from,size_t n,void*,int);          // both: how many bytes were written, 0 = it did not work
size_t compression_decode_buffer(uint8_t*to,size_t room,const uint8_t*from,size_t n,void*,int);

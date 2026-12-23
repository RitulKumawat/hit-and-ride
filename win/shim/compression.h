// Apple's <compression.h> with the compressor that is part of Windows. Rides saved on a Mac use another method and cannot be read here, or the other way round.
#pragma once
#include <cstddef>
#include <cstdint>
enum { COMPRESSION_LZFSE=0 };
size_t compression_encode_buffer(uint8_t*to,size_t room,const uint8_t*from,size_t n,void*,int); size_t compression_decode_buffer(uint8_t*to,size_t room,const uint8_t*from,size_t n,void*,int);

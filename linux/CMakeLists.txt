# The Linux version. From the folder above:
#   cmake -S linux -B build/linux -G Ninja && cmake --build build/linux -j 4
# makes build/linux/hit-and-ride. The shaders are translated here, too, and become part of the program.
cmake_minimum_required(VERSION 3.24)
if(NOT CMAKE_CXX_COMPILER AND NOT DEFINED ENV{CXX})
  set(CMAKE_CXX_COMPILER clang++)          # the game uses vector types and blocks that only clang knows
endif()
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()
project(hit-and-ride LANGUAGES CXX)
if(NOT CMAKE_CXX_COMPILER_ID MATCHES "Clang")
  message(FATAL_ERROR "The game needs clang++ (package clang), not ${CMAKE_CXX_COMPILER}.")
endif()
option(NATIVE "For the processor of this computer only (faster); OFF: for every one since about 2013" ON)

find_package(Vulkan 1.3 REQUIRED COMPONENTS glslc)
find_package(PkgConfig REQUIRED)
pkg_check_modules(SDL3 REQUIRED IMPORTED_TARGET sdl3>=3.2)
pkg_check_modules(HARFBUZZ REQUIRED IMPORTED_TARGET harfbuzz>=7)
pkg_check_modules(ZSTD REQUIRED IMPORTED_TARGET libzstd)
find_package(Threads REQUIRED)

get_filename_component(ROOT ${CMAKE_CURRENT_SOURCE_DIR}/.. ABSOLUTE)

# ---- shaders: list.txt says which there are; every one is compiled on its own
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS shaders/list.txt)
file(GLOB GLSL CONFIGURE_DEPENDS shaders/*.glsl)
file(STRINGS shaders/list.txt LINES)
set(SPV ${CMAKE_CURRENT_BINARY_DIR}/spirv)
file(MAKE_DIRECTORY ${SPV})
set(CODE "// made by linux/CMakeLists.txt\n#include <cstddef>\n#include <cstdint>\nstruct Spirv { const char*name; const uint32_t*code; size_t bytes; };\n")
set(TABLE "")
set(COUNT 0)
foreach(LINE ${LINES})
  separate_arguments(NAMES UNIX_COMMAND "${LINE}")
  list(POP_FRONT NAMES STAGE)
  string(TOUPPER ${STAGE} S)
  string(REPLACE "VERT" "VS" S ${S})
  string(REPLACE "FRAG" "FS" S ${S})
  string(REPLACE "COMP" "CS" S ${S})
  foreach(NAME ${NAMES})
    string(REPLACE "+leafy" "" ENTRY ${NAME})
    string(REPLACE "+" "_" FILE ${NAME})
    set(MORE "")
    if(NOT ENTRY STREQUAL NAME)
      set(MORE -DLEAFY_ON)
    endif()
    add_custom_command(OUTPUT ${SPV}/${FILE}.inc
      COMMAND Vulkan::glslc -std=460 --target-env=vulkan1.3 -O -mfmt=num -DGAME_GLSL -DSTAGE_${S} -DE_${ENTRY} ${MORE} -fshader-stage=${STAGE} ${CMAKE_CURRENT_SOURCE_DIR}/shaders/game.glsl -o ${SPV}/${FILE}.inc
      DEPENDS ${GLSL} ${ROOT}/src/shared.h VERBATIM COMMENT "Shader ${NAME}")
    list(APPEND INCS ${SPV}/${FILE}.inc)
    string(APPEND CODE "static const uint32_t ${FILE}[]={\n#include \"${FILE}.inc\"\n};\n")
    string(APPEND TABLE "    {\"${NAME}\",${FILE},sizeof ${FILE}},\n")
    math(EXPR COUNT "${COUNT}+1")
  endforeach()
endforeach()
file(GENERATE OUTPUT ${SPV}/spirv.cpp CONTENT "${CODE}extern const Spirv SPIRV[]; extern const size_t SPIRVS;\nconst Spirv SPIRV[]={\n${TABLE}}; const size_t SPIRVS=${COUNT};\n")
set_source_files_properties(${SPV}/spirv.cpp PROPERTIES GENERATED TRUE OBJECT_DEPENDS "${INCS}")

# ---- the game is the same as on a Mac; what macOS provided comes from linux/
set(GAME race.cpp items.cpp rivals.cpp riders.cpp crash.cpp track.cpp music.cpp engine.cpp stb.cpp game.mm tv.mm hud.mm bikes.mm models.mm cars.mm pickups.mm props.mm city.mm outfit.mm assets.mm sound.mm)
list(TRANSFORM GAME PREPEND ${ROOT}/src/)
file(GLOB THIRD CONFIGURE_DEPENDS ${ROOT}/third_party/*.cpp)
set(OURS main.cpp metal.cpp renderer.cpp flora.cpp ui.cpp paint.cpp sound.cpp pad.cpp system.cpp)
set_source_files_properties(${GAME} PROPERTIES LANGUAGE CXX)

add_library(options INTERFACE)
target_compile_features(options INTERFACE cxx_std_20)
target_compile_options(options INTERFACE -O2 -fblocks -ffp-contract=off "SHELL:-include ${CMAKE_CURRENT_SOURCE_DIR}/shim/prefix.h" "SHELL:-iquote ${ROOT}/src"
  -Wall -Wno-unused -Wno-deprecated-declarations -Wno-import-preprocessor-directive-pedantic -Wno-missing-braces -Wno-misleading-indentation -Wno-parentheses -Wno-sign-compare -Wno-unknown-pragmas -Wno-ignored-attributes -Wno-pass-failed -Wno-empty-body)
if(CMAKE_SYSTEM_PROCESSOR STREQUAL "x86_64")
  target_compile_options(options INTERFACE $<IF:$<BOOL:${NATIVE}>,-march=native,-march=x86-64-v3>)
endif()
target_include_directories(options INTERFACE shim)
target_link_libraries(options INTERFACE Vulkan::Vulkan PkgConfig::SDL3 PkgConfig::HARFBUZZ PkgConfig::ZSTD Threads::Threads)

add_executable(hit-and-ride ${GAME} ${THIRD} ${OURS} ${SPV}/spirv.cpp)
target_link_libraries(hit-and-ride PRIVATE options)

# ---- tests that need neither a window nor the pictures: cmake --build build/linux --target tests && ctest --test-dir build/linux
enable_testing()
add_executable(padtest EXCLUDE_FROM_ALL padtest.cpp pad.cpp system.cpp ${ROOT}/src/engine.cpp)
target_link_libraries(padtest PRIVATE options)
add_custom_target(tests DEPENDS padtest)
add_test(NAME padtest COMMAND padtest)

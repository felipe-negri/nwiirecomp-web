# Browser build of a recompiled game: the export/ directory written by
# nwiirecomp (generated C++ + its copy of nWiiRuntime) linked to WASM with
# pthreads (CPU thread) and WebGL2 (GX renderer on the main thread).
cmake_minimum_required(VERSION 3.20)
project(NWiiWeb LANGUAGES C CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

set(EXPORT_DIR "" CACHE PATH "nwiirecomp export/ directory")
set(GAME_DATA "" CACHE PATH "directory packed as /game (sys/ + config.toml)")
if(NOT EXPORT_DIR OR NOT GAME_DATA)
  message(FATAL_ERROR "EXPORT_DIR and GAME_DATA are required")
endif()

include(FetchContent)
FetchContent_Declare(tomlplusplus
  GIT_REPOSITORY https://github.com/marzer/tomlplusplus.git
  GIT_TAG v3.4.0)
FetchContent_MakeAvailable(tomlplusplus)

add_subdirectory(${EXPORT_DIR}/nWiiRuntime runtime)

file(GLOB GAME_SRC ${EXPORT_DIR}/output_*.cpp)
add_executable(game ${EXPORT_DIR}/nWiiRuntime/src/core/main.cpp
                    ${EXPORT_DIR}/main_output.cpp ${GAME_SRC})
target_include_directories(game PRIVATE ${EXPORT_DIR} ${EXPORT_DIR}/nWiiRuntime/src
                                        ${EXPORT_DIR}/nWiiRuntime/include)
target_link_libraries(game PRIVATE nwiiruntime)
set_target_properties(game PROPERTIES OUTPUT_NAME game SUFFIX ".js")
target_link_options(game PRIVATE
  # wasm-opt -O3 over ~50 MB of generated code takes ~20 min for little gain; LLVM already ran -O2/-O3
  -O1
  -sUSE_SDL=2 -pthread -fwasm-exceptions -sSUPPORT_LONGJMP=wasm
  -sMIN_WEBGL_VERSION=2 -sMAX_WEBGL_VERSION=2 -sFULL_ES3=1
  -sPTHREAD_POOL_SIZE=4 -sDEFAULT_PTHREAD_STACK_SIZE=16MB -sSTACK_SIZE=4MB
  -sINITIAL_MEMORY=768MB -sALLOW_MEMORY_GROWTH=1 -sMAXIMUM_MEMORY=2GB
  -sWASMFS=1 -sFORCE_FILESYSTEM=1 -sEXIT_RUNTIME=0 -sENVIRONMENT=web,worker
  -sEXPORTED_RUNTIME_METHODS=callMain,ENV
  "--preload-file=${GAME_DATA}@/game"
  "--pre-js=${CMAKE_CURRENT_SOURCE_DIR}/fetch_size.pre.js")

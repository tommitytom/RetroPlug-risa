# risa's RetroPlug pack, built on its own against the pack SDK: tools/ci.sh configures this file with RetroPlugSDK_DIR
# set to the SDK's cmake/ folder. TypeScript only (its app, ui, views, cli and protocol halves), and it carries nothing
# of risa itself: risa's ROMs and files are its author's to publish. C and C++ are enabled because the SDK's config
# defines its testing libraries, though nothing of this pack compiles.
cmake_minimum_required(VERSION 3.27...3.31)  # 3.27: what RetroPlug's root requires; it also sets CMP0091 NEW

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type (Release, Debug, RelWithDebInfo, MinSizeRel)" FORCE)
endif()

project(retroplug-risa LANGUAGES C CXX)

find_package(RetroPlugSDK REQUIRED CONFIG)
retroplug_package(risa DIR "${CMAKE_CURRENT_SOURCE_DIR}")
retroplug_pack(risa TS_HALVES)

cmake_minimum_required(VERSION 3.17)
project(bs4_terrain LANGUAGES CXX)

set(GODOTCPP_TARGET template_release CACHE STRING "Godot target")
# OS est également utilisé par print_string.cpp dans godot-cpp 4.5.
set(GODOTCPP_BUILD_PROFILE "${CMAKE_CURRENT_BINARY_DIR}/profile.json" CACHE FILEPATH "Classes du terrain" FORCE)
file(WRITE "${GODOTCPP_BUILD_PROFILE}" [[
{"enabled_classes": ["RefCounted", "SurfaceTool", "ArrayMesh", "OS"]}
]])
if(MSVC)
    set(CMAKE_MSVC_RUNTIME_LIBRARY MultiThreaded)
    add_compile_options(/fp:precise)
elseif(CMAKE_CXX_COMPILER_ID MATCHES "Clang|GNU")
    add_compile_options(-ffp-contract=off)
endif()
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    set(GODOTCPP_USE_STATIC_CPP ON CACHE BOOL "Inclure le runtime C++ dans la bibliothèque")
endif()
add_subdirectory("${GODOT_CPP_DIR}" godot-cpp)

add_library(terrain SHARED terrain.cpp)
target_compile_features(terrain PRIVATE cxx_std_17)
target_link_libraries(terrain PRIVATE godot::cpp)
set_target_properties(terrain PROPERTIES RUNTIME_OUTPUT_DIRECTORY "$<1:${CMAKE_CURRENT_BINARY_DIR}>")

cmake_minimum_required(VERSION 3.17)
project(bs4_terrain LANGUAGES CXX)

set(GODOTCPP_TARGET template_release CACHE STRING "Godot target")
# OS est également utilisé par print_string.cpp dans godot-cpp 4.5.
set(GODOTCPP_BUILD_PROFILE "${CMAKE_CURRENT_BINARY_DIR}/profile.json" CACHE FILEPATH "Classes du prototype" FORCE)
file(WRITE "${GODOTCPP_BUILD_PROFILE}" [[
{"enabled_classes": ["RefCounted", "SurfaceTool", "ArrayMesh", "OS"]}
]])
if(CMAKE_CXX_COMPILER_ID MATCHES "Clang|GNU")
    add_compile_options(-ffp-contract=off)
endif()
add_subdirectory("${GODOT_CPP_DIR}" godot-cpp)

add_library(terrain SHARED terrain.cpp)
target_compile_features(terrain PRIVATE cxx_std_17)
target_link_libraries(terrain PRIVATE godot::cpp)

# Seule la machine qui fait la mesure charge cette bibliothèque hors du projet.
file(GENERATE OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/terrain.gdextension" CONTENT
"[configuration]
entry_symbol = \"terrain_init\"
compatibility_minimum = \"4.5\"

[libraries]
$<GENEX_EVAL:$<TARGET_PROPERTY:godot-cpp,GODOTCPP_PLATFORM>> = \"$<TARGET_FILE_NAME:terrain>\"
")

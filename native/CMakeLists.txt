cmake_minimum_required(VERSION 3.25)
project(ash_kernels LANGUAGES CXX)

include(FetchContent)
# godot-cpp 10.0.1-stable. Only generate the classes used by the adapter.
FetchContent_Declare(godot_cpp
    URL https://codeload.github.com/godotengine/godot-cpp/zip/7d69bf214ce5f4bd2a75ce9047f606bdd536e679
    URL_HASH SHA256=65e7483ec566c685ad371dd02fb205031a86d9676e24f30c415a7bcf26ac9131)
set(GODOTCPP_API_VERSION "4.8" CACHE STRING "")
set(GODOTCPP_TARGET "template_release" CACHE STRING "")
set(GODOTCPP_BUILD_PROFILE "${CMAKE_CURRENT_SOURCE_DIR}/profile.json" CACHE FILEPATH "")
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded" CACHE STRING "")
FetchContent_MakeAvailable(godot_cpp)

add_library(ash_kernels SHARED bindings.cpp ground.cpp)
target_compile_features(ash_kernels PRIVATE cxx_std_17)
target_link_libraries(ash_kernels PRIVATE godot-cpp)

install(TARGETS ash_kernels RUNTIME DESTINATION .)
install(FILES ash_kernels.gdextension ash_kernels.gdextension.uid "${godot_cpp_SOURCE_DIR}/LICENSE.md" DESTINATION .)

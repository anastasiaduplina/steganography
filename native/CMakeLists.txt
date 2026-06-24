cmake_minimum_required(VERSION 3.18.1)
project(jpegstego_desktop)

cmake_policy(SET CMP0057 NEW)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

include(FetchContent)
set(JPEG_LIB_VERSION "2.1.5.1")
FetchContent_Declare(
    libjpeg-turbo
    GIT_REPOSITORY https://github.com/libjpeg-turbo/libjpeg-turbo.git
    GIT_TAG ${JPEG_LIB_VERSION}
)
set(ENABLE_SHARED OFF CACHE BOOL "" FORCE)
set(ENABLE_STATIC ON CACHE BOOL "" FORCE)
set(WITH_TURBOJPEG OFF CACHE BOOL "" FORCE)
set(WITH_JAVA OFF CACHE BOOL "" FORCE)
set(WITH_TOOLS OFF CACHE BOOL "" FORCE)
set(WITH_TESTS OFF CACHE BOOL "" FORCE)
FetchContent_MakeAvailable(libjpeg-turbo)

set(JPEG_STEGO_ROOT ${CMAKE_CURRENT_SOURCE_DIR}/../android/src/main/cpp)

add_library(jpegstego SHARED
    ${JPEG_STEGO_ROOT}/io/jpeg_coef_io.cpp
    ${JPEG_STEGO_ROOT}/methods/jpeg_stego_dct.cpp
    ${JPEG_STEGO_ROOT}/methods/jpeg_stego_robust2.cpp
    ${JPEG_STEGO_ROOT}/methods/jpeg_stego_residual.cpp
)
target_link_libraries(jpegstego PRIVATE jpeg-static)
target_include_directories(jpegstego PRIVATE
    ${JPEG_STEGO_ROOT}/include
    ${JPEG_STEGO_ROOT}/io
    ${JPEG_STEGO_ROOT}/util
    ${libjpeg-turbo_SOURCE_DIR}
    ${libjpeg-turbo_BINARY_DIR}
)

if(APPLE)
  set_target_properties(jpegstego PROPERTIES
    INSTALL_RPATH "@loader_path"
    BUILD_WITH_INSTALL_RPATH TRUE
  )
endif()

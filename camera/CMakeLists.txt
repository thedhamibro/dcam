cmake_minimum_required(VERSION 3.21)
project(dcam-camera LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Qml Multimedia)
find_package(PkgConfig REQUIRED)
pkg_check_modules(GST REQUIRED IMPORTED_TARGET gstreamer-1.0>=1.22 gstreamer-app-1.0 gstreamer-video-1.0)
qt_standard_project_setup(REQUIRES 6.8)

qt_add_qml_module(dcamcamera
  URI Dcam.Camera
  VERSION 1.0
  PLUGIN_TARGET dcamcamera
  OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/qml/Dcam/Camera"
  SOURCES camerasession.h camerasession.cpp cameracontrols.h cameracontrols.cpp
)
target_compile_options(dcamcamera PRIVATE -Wall -Wextra)
target_link_libraries(dcamcamera PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Multimedia PkgConfig::GST)

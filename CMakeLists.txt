cmake_minimum_required(VERSION 3.5)
project(orbslam3)

# You should set the PYTHONPATH to your own python site-packages path
set(ENV{PYTHONPATH} "/opt/ros/jazzy/lib/python3.12/site-packages/")

set(CMAKE_MODULE_PATH ${CMAKE_MODULE_PATH} ${CMAKE_CURRENT_SOURCE_DIR}/CMakeModules)

set(PANGOLIN_ROOT_DIR "" CACHE PATH "Path to the Pangolin source root")
if(NOT PANGOLIN_ROOT_DIR AND DEFINED ENV{PANGOLIN_ROOT_DIR})
  set(PANGOLIN_ROOT_DIR "$ENV{PANGOLIN_ROOT_DIR}" CACHE PATH "" FORCE)
endif()

if(NOT PANGOLIN_ROOT_DIR)
  set(PANGOLIN_ROOT_DIR "${CMAKE_CURRENT_SOURCE_DIR}/third_party/Pangolin" CACHE PATH
      "Path to the Pangolin source root" FORCE)
endif()

# Pangolin exports PangolinConfig.cmake from its build directory.
set(Pangolin_DIR "" CACHE PATH "Path to PangolinConfig.cmake")
if(NOT Pangolin_DIR)
  set(Pangolin_DIR "${PANGOLIN_ROOT_DIR}/build" CACHE PATH
      "Path to PangolinConfig.cmake" FORCE)
endif()

# Default to C++14
if(NOT CMAKE_CXX_STANDARD)
  set(CMAKE_CXX_STANDARD 14)
endif()

if(CMAKE_COMPILER_IS_GNUCXX OR CMAKE_CXX_COMPILER_ID MATCHES "Clang")
  add_compile_options(-Wall -Wextra -Wpedantic)
endif()

find_package(ament_cmake REQUIRED)
find_package(rclcpp REQUIRED)
find_package(sensor_msgs REQUIRED)
find_package(cv_bridge REQUIRED)
find_package(message_filters REQUIRED)
find_package(ORB_SLAM3 REQUIRED)
# FindORB_SLAM3 derives Sophus_DIR from the selected ORB-SLAM3 tree unless an
# explicit developer override was supplied.
find_package(Sophus REQUIRED CONFIG NO_DEFAULT_PATH PATHS "${Sophus_DIR}")
# Restrict discovery to the configured build directory so CMake does not
# silently use an unrelated Pangolin installation from its package registry.
find_package(Pangolin REQUIRED CONFIG NO_DEFAULT_PATH PATHS "${Pangolin_DIR}")
find_package(OpenCV 4.6 REQUIRED)

include(CTest)


include_directories(
  include
  ${ORB_SLAM3_ROOT_DIR}/include
  ${ORB_SLAM3_ROOT_DIR}/include/CameraModels
  ${ORB_SLAM3_ROOT_DIR}/Thirdparty/Sophus
)

link_directories(
  include
  ${ORB_SLAM3_ROOT_DIR}/lib
  ${Pangolin_DIR}
)

set(CMAKE_INSTALL_RPATH "${ORB_SLAM3_ROOT_DIR}/lib;${Pangolin_DIR}")
set(CMAKE_INSTALL_RPATH_USE_LINK_PATH TRUE)

add_executable(mono
  src/monocular/mono.cpp
  src/monocular/monocular-slam-node.cpp
)
ament_target_dependencies(mono rclcpp sensor_msgs cv_bridge ORB_SLAM3 Pangolin OpenCV)

add_executable(rgbd
  src/rgbd/rgbd.cpp
  src/rgbd/rgbd-slam-node.cpp
)
ament_target_dependencies(rgbd rclcpp sensor_msgs cv_bridge message_filters ORB_SLAM3 Pangolin OpenCV)

add_executable(stereo
  src/stereo/stereo.cpp
  src/stereo/stereo-slam-node.cpp
)
ament_target_dependencies(stereo rclcpp sensor_msgs cv_bridge message_filters
ORB_SLAM3 Pangolin OpenCV)

add_library(stereo_camera_info_validator
  src/stereo/stereo-camera-info-validator.cpp
)
ament_target_dependencies(stereo_camera_info_validator sensor_msgs OpenCV)
target_link_libraries(stereo stereo_camera_info_validator)

if(BUILD_TESTING)
  add_executable(stereo_camera_info_validator_test
    test/stereo_camera_info_validator_test.cpp
  )
  ament_target_dependencies(stereo_camera_info_validator_test sensor_msgs OpenCV)
  target_link_libraries(stereo_camera_info_validator_test stereo_camera_info_validator)
  add_test(NAME stereo_camera_info_validator_test
    COMMAND stereo_camera_info_validator_test
      ${CMAKE_CURRENT_SOURCE_DIR}/test/fixtures/double_sphere_stereo.yaml)
endif()

add_executable(stereo-inertial
  src/stereo-inertial/stereo-inertial.cpp
  src/stereo-inertial/stereo-inertial-node.cpp
)
ament_target_dependencies(stereo-inertial rclcpp sensor_msgs cv_bridge ORB_SLAM3 Pangolin OpenCV)

install(TARGETS mono rgbd stereo stereo-inertial
  DESTINATION lib/${PROJECT_NAME})

# Install launch files.
#install(DIRECTORY launch config vocabulary
#  DESTINATION share/${PROJECT_NAME}/)

ament_package()

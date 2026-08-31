cmake_minimum_required(VERSION 3.8)
project(testnodes)

if(CMAKE_COMPILER_IS_GNUCXX OR CMAKE_CXX_COMPILER_ID MATCHES "Clang")
  add_compile_options(-Wall -Wextra -Wpedantic)
endif()

find_package(ament_cmake REQUIRED)
find_package(rclcpp REQUIRED)
find_package(std_msgs REQUIRED)

# the c++ mirror of sanity_check's talker. same topic, different language,
# so you can point one at the python listener and prove the c++ toolchain works.
add_executable(cpp_talker src/cpp_talker.cpp)
ament_target_dependencies(cpp_talker rclcpp std_msgs)

install(TARGETS cpp_talker
  DESTINATION lib/${PROJECT_NAME})

ament_package()

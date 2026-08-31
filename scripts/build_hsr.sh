#!/bin/bash
# builds the HSR workspace. run this INSIDE the container:
#   docker compose exec ros2 /scripts/build_hsr.sh
#
# first run is long (toyota's stack is ~80 packages of c++). subsequent runs
# only rebuild what changed.
set -e

if [ ! -d /ros2_ws/src/hsr ]; then
  echo "no /ros2_ws/src/hsr — run ./scripts/fetch_hsr.sh on the host first."
  exit 1
fi

source /opt/ros/humble/setup.bash

echo "== rosdep: resolving apt deps =="
# the Dockerfile wipes /var/lib/apt/lists to keep the image small, and rosdep
# shells out to plain `apt-get install` without updating first — so without
# this it fails with "Unable to locate package ros-humble-<anything>".
apt-get update

# the base image ships a rosdep cache that may be stale; update is cheap
# compared to the build that follows.
rosdep update --rosdistro humble
rosdep install --from-paths /ros2_ws/src -y --ignore-src

echo ""
echo "== colcon build =="
cd /ros2_ws
# Release build: HSR's planners are unusably slow without optimisation.
colcon build --symlink-install --cmake-args -DCMAKE_BUILD_TYPE=Release

echo ""
echo "built. open a NEW shell (or source install/setup.bash) then:"
echo "  ros2 launch hsrb_gazebo_launch hsrb_empty_world.launch.py"

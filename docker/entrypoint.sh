#!/bin/bash
# sources ros, then runs whatever you asked for. that's the whole job.
set -e

# /usr/lib/wsl/lib is a bind mount, so it only exists now — not at image
# build time. rebuild the linker cache so mesa can find libd3d12.so.
if [ -d /usr/lib/wsl/lib ]; then
  ldconfig 2>/dev/null || true
fi

source /opt/ros/humble/setup.bash

# workspace overlay, if you've built one. no drama if you haven't.
if [ -f /ros2_ws/install/setup.bash ]; then
  source /ros2_ws/install/setup.bash
fi

# run whatever you asked for. in the command line.
exec "$@"

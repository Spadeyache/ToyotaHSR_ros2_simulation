#!/bin/bash
# sources ros, then runs whatever you asked for. that's the whole job.
set -e

source /opt/ros/humble/setup.bash

# workspace overlay, if you've built one. no drama if you haven't.
if [ -f /ros2_ws/install/setup.bash ]; then
  source /ros2_ws/install/setup.bash
fi

# run whatever you asked for. in the command line.
exec "$@"

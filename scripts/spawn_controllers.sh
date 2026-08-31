#!/bin/bash
# activates every HSR controller, with a timeout long enough to survive a slow
# sim. run this INSIDE the container, after the world has finished launching:
#   docker compose exec ros2 /scripts/spawn_controllers.sh
#
# why this exists: the world launch spawns controllers with the default 10s
# timeout. when the sim runs below real time that 10s of wall clock isn't
# enough for controller_manager to answer, the spawners die, and you end up
# with a robot that renders WHITE in rviz (no /joint_states) and won't drive
# (omni_base_controller never activates). re-running the spawners with a long
# timeout fixes it — "Controller already loaded, skipping load_controller" in
# the output is expected and harmless.
set -u

source /opt/ros/humble/setup.bash
source /ros2_ws/install/setup.bash

TIMEOUT="${CM_TIMEOUT:-90}"

CONTROLLERS=(
  joint_state_broadcaster
  arm_trajectory_controller
  head_trajectory_controller
  gripper_controller
  motion_command_limitter_controller
  omni_base_controller
)

echo "== activating ${#CONTROLLERS[@]} controllers (timeout ${TIMEOUT}s each) =="
for c in "${CONTROLLERS[@]}"; do
  printf -- '-- %-36s ' "$c"
  if out=$(timeout $((TIMEOUT + 40)) ros2 run controller_manager spawner "$c" \
             --controller-manager-timeout "$TIMEOUT" 2>&1); then
    echo "$out" | grep -q "Configured and activated" && echo "ok" || echo "?? (see below)"
  else
    echo "FAILED"
  fi
  echo "$out" | sed 's/\x1b\[[0-9;]*m//g' | grep -iE "error|fatal" | head -2 | sed 's/^/     /'
done

echo ""
echo "== result =="
ros2 control list_controllers 2>&1 | sed 's/\x1b\[[0-9;]*m//g'

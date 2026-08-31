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
# NOTE: no `set -u` — ros2 setup.bash reads unbound vars and would abort.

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

# snapshot what's already up. when the sim is fast enough, the launch file's
# own spawners win the race and everything is active before we get here —
# re-running the spawner on an active controller fails with "Failed to
# configure controller", which looks alarming but only means "already done".
STATE=$(ros2 control list_controllers 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g')

echo "== activating ${#CONTROLLERS[@]} controllers (timeout ${TIMEOUT}s each) =="
failed=0
for c in "${CONTROLLERS[@]}"; do
  printf -- '-- %-36s ' "$c"

  if echo "$STATE" | grep -qE "^${c}[[:space:]].*[[:space:]]active[[:space:]]*$"; then
    echo "already active, skipped"
    continue
  fi

  out=$(timeout $((TIMEOUT + 40)) ros2 run controller_manager spawner "$c" \
          --controller-manager-timeout "$TIMEOUT" 2>&1)
  clean=$(echo "$out" | sed 's/\x1b\[[0-9;]*m//g')

  if echo "$clean" | grep -q "Configured and activated"; then
    echo "ok"
  # the spawner also reports failure when it lost a race and the controller
  # came up underneath it — check the real state before believing it.
  elif ros2 control list_controllers 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' \
       | grep -qE "^${c}[[:space:]].*[[:space:]]active[[:space:]]*$"; then
    echo "ok (came up during the attempt)"
  else
    echo "FAILED"
    failed=$((failed + 1))
    echo "$clean" | grep -iE "error|fatal" | head -2 | sed 's/^/     /'
  fi
done

echo ""
echo "== result =="
ros2 control list_controllers 2>&1 | sed 's/\x1b\[[0-9;]*m//g'

n_active=$(ros2 control list_controllers 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -cE '[[:space:]]active[[:space:]]*$')
echo ""
echo "active: ${n_active} / ${#CONTROLLERS[@]}"
if [ "$n_active" -eq "${#CONTROLLERS[@]}" ]; then
  echo "all controllers up — the robot is ready to drive."
else
  echo "some controllers are not active. re-run this script; if it persists,"
  echo "check that the sim is actually stepping:  ros2 topic hz /clock"
fi

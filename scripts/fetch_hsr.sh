#!/bin/bash
# clones toyota's open-source HSR stack for ROS 2 humble into ros2_ws/src/hsr/.
# run this on the HOST (wsl2), not in the container — it's just git.
#
# source of truth for this list:
#   https://github.com/hsr-project/hsr_ros2_doc/blob/humble/docs/setup_sim_en.md
#
# these are cloned, not vendored: ros2_ws/src/hsr/ is gitignored, so our repo
# stays our code. rerun any time to update — existing clones are pulled, not
# re-cloned.
set -e

HSR_DIR="$(cd "$(dirname "$0")/.." && pwd)/ros2_ws/src/hsr"
BRANCH=humble

REPOS=(
  hsrb_controllers
  hsrb_common
  hsrb_drivers
  hsrb_launch
  hsrb_manipulation
  hsrb_rosnav
  hsrb_simulator
  hsr_common
  hsrb_teleop
  tmc_gazebo
  tmc_teleop
  tmc_common
  tmc_common_msgs
  tmc_drivers
  tmc_database
  tmc_manipulation
  tmc_manipulation_base
  tmc_manipulation_planner
  tmc_point_cloud
  tmc_realtime_control
  tmc_voice
  tmc_navigation
  # not in toyota's setup_sim guide, but you want both for simulation work:
  # hsrb_moveit    -> moveit2 arm planning + the rviz MotionPlanning gui
  # hsrb_interfaces-> the python api (ihsrb), how you actually script the robot
  hsrb_moveit
  hsrb_interfaces
)

# NOT in toyota's setup guide, but required: hsrb_gz_ros2_control depends on
# gz_ros2_control, and humble only ever released ign_ros2_control to apt. so
# rosdep can't find it and we build it from source. <org>/<repo> form.
EXTRA_REPOS=(
  ros-controls/gz_ros2_control
)

mkdir -p "$HSR_DIR"
cd "$HSR_DIR"

clone_or_pull() {
  local org="$1" repo="$2"
  if [ -d "$repo/.git" ]; then
    echo "-- $repo: already here, pulling"
    git -C "$repo" pull --ff-only
  else
    echo "-- $repo: cloning ($org)"
    git clone --depth 1 -b "$BRANCH" "https://github.com/$org/$repo.git"
  fi
}

echo "== fetching ${#REPOS[@]} HSR repos ($BRANCH) into $HSR_DIR =="
for repo in "${REPOS[@]}"; do
  clone_or_pull hsr-project "$repo"
done

echo ""
echo "== fetching ${#EXTRA_REPOS[@]} extra dependency repos =="
for entry in "${EXTRA_REPOS[@]}"; do
  clone_or_pull "${entry%%/*}" "${entry##*/}"
done

# packages that only matter on the real robot, or that need hardware SDKs we
# don't have. upstream's setup guide deletes these too — without this the
# build fails on missing proprietary deps.
echo ""
echo "== dropping real-robot-only packages =="
for junk in hsrb_launch/hsrb_robot_launch \
            hsrb_simulator/hsrb_rviz_simulator \
            tmc_drivers/tmc_pgr_camera \
            gz_ros2_control/gz_ros2_control_demos \
            gz_ros2_control/gz_ros2_control_tests \
            gz_ros2_control/ign_ros2_control_demos; do
  if [ -e "$junk" ]; then
    echo "-- removing $junk"
    rm -rf "$junk"
  fi
done

# force gazebo onto the ogre v1 render engine.
#
# ogre2 (the default) calls GL3PlusTextureGpu::copyTo, which mesa's d3d12
# driver does not implement — under WSL with the GPU enabled, gazebo throws
# Ogre::UnimplementedException and dies on startup, taking controller_manager
# and /clock with it. ogre v1 doesn't use that path and runs fine on the GPU.
#
# without this patch you must choose between a GPU (gazebo crashes) and a
# working sim (llvmpipe, real-time factor ~0.12). with it you get both:
# measured RTF 0.5, /joint_states 75Hz, /scan 10Hz.
echo ""
echo "== patching gazebo to use the ogre v1 render engine =="
BRINGUP="$HSR_DIR/hsrb_simulator/hsrb_gazebo_bringup/launch/gazebo_bringup.launch.py"
if [ -f "$BRINGUP" ]; then
  if grep -q -- '--render-engine ogre' "$BRINGUP"; then
    echo "-- already patched"
  else
    sed -i "s|('gz_args', ' -r -v 3 ' + world_file_name)|('gz_args', ' -r -v 3 --render-engine ogre ' + world_file_name)|" "$BRINGUP"
    grep -q -- '--render-engine ogre' "$BRINGUP" \
      && echo "-- patched gazebo_bringup.launch.py" \
      || echo "-- WARNING: patch did not apply, upstream may have changed that line"
  fi
else
  echo "-- WARNING: $BRINGUP not found"
fi

echo ""
echo "done. next: docker compose exec ros2 /scripts/build_hsr.sh"

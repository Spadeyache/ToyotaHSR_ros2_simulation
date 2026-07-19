# ros2-with-gazebo

ROS2 Humble + Gazebo in a docker container inside WSL2, talking to Isaac Sim
running natively on Windows. Humble (not the newer Jazzy) because the Toyota
HSR community runs on it, and that's where this is headed. The container and Isaac Sim find each other over
DDS, which is why half of this setup is networking and not robotics.

There's a `sanity_check` package with two tests: one proves ROS2 works at all,
one proves the Gazebo bridge works. Run them before building anything real, and
rerun them the moment something feels haunted.

## what you need first

- Windows 11 with WSL2 and Ubuntu 24.04
- Docker Desktop with WSL2 integration turned on
- an NVIDIA gpu with a current Windows driver (WSL2 borrows it — don't install
  a driver inside WSL, that path leads to sadness)
- Isaac Sim on the Windows side, if you're doing the bridge part

## run it

Everything below happens inside WSL2, from the repo root.

```bash
# sanity-check the machine itself
./scripts/check_setup.sh

# build and enter the container
docker compose up -d --build
docker compose exec ros2 bash
```

First time in the container, build the workspace:

```bash
cd /ros2_ws
colcon build --symlink-install
source install/setup.bash
```

### test 1: does ROS2 work

```bash
ros2 launch sanity_check talker_listener.launch.py
```

You should see the talker sending `ping 0`, `ping 1`, ... and the listener
echoing them back. If the listener is silent, DDS is unhappy — check that
you're actually on host networking.

### test 2: does the Gazebo bridge work

```bash
ros2 launch sanity_check gazebo_test.launch.py
```

That starts an empty Gazebo world (nothing to look at, that's the point) plus
a bridge for `/clock`. In a second terminal:

```bash
docker compose exec ros2 bash
ros2 topic echo /clock
```

Timestamps scrolling by = Gazebo and ROS2 are talking. No robot yet, just the
pipe. Robots come later.

## test 3: drive an actual robot

The ros_gz install ships demo robots, so there's nothing to build. This
spawns two little diff-drive vehicles in Gazebo with the bridge already
wired up:

```bash
ros2 launch ros_gz_sim_demos diff_drive.launch.py
```

Second terminal, drive the blue one with your keyboard:

```bash
docker compose exec ros2 bash
ros2 run teleop_twist_keyboard teleop_twist_keyboard --ros-args -r cmd_vel:=/model/vehicle_blue/cmd_vel
```

Keys are on screen (i/j/k/l, mostly). Robot moves in the Gazebo window =
the whole sim pipeline works: your keys -> ROS2 topic -> bridge -> gazebo
physics -> wheels. This is the same pipe HSR will use later, just with a
fancier robot on the end of it.

## the Isaac Sim side

Isaac Sim on Windows and this container speak the same DDS, so in theory they
just see each other. In practice:

- run `./scripts/check_setup.sh` and note the WSL2 IP it prints
- in Isaac Sim, enable the ROS2 bridge extension and set `ROS_DOMAIN_ID=0`
  to match the container
- both sides use Fast DDS, so keep `RMW_IMPLEMENTATION=rmw_fastrtps_cpp`
- if topics don't show up cross-machine, it's the Windows firewall or WSL2's
  NAT getting between multicast and you. Mirrored networking mode in
  `.wslconfig` (`networkingMode=mirrored`) fixes most of it on Win11

Quick cross-check: run the talker in the container, then look for
`/sanity_ping` from Isaac Sim's side. If it's there, you're done with setup.

## gui apps

The compose file mounts the X11 socket, so `gz sim` and rviz2 render through
WSLg. If windows don't appear, make sure WSLg works at all (`wsl.exe --update`
on the Windows side) before blaming the container.

## what's where

`docker/` is the image, `ros2_ws/` is the workspace (mounted into the
container, so edits on the host show up live), `scripts/check_setup.sh` is the
preflight check, and `web/index.html` is a one-page ROS2 cheat sheet — open it
in a browser when you forget what `ros2 topic echo` is called. Again.

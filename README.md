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

## gui apps, and the gpu

The compose file mounts the X11 socket, so `gz sim` and rviz2 render through
WSLg. If windows don't appear, make sure WSLg works at all (`wsl.exe --update`
on the Windows side) before blaming the container.

Windows appearing is not the same as the gpu being used. Check which it is:

```bash
docker compose exec ros2 glxinfo -B | grep "OpenGL renderer"
```

`llvmpipe` means mesa gave up and is rendering on the CPU — gazebo crawls at a
real-time factor around 0.12 while your gpu sits idle. You want
`D3D12 (NVIDIA ...)`. Getting there took **five** things, and missing any one of
them either falls back to llvmpipe or crashes gazebo outright:

- `/dev/dxg` as a device — `gpus: all` alone does not expose it
- `/usr/lib/wsl/lib` mounted — holds `libd3d12.so`
- `/usr/lib/wsl/drivers` mounted — the actual gpu driver. mounting only `lib/`
  is not enough
- `MESA_D3D12_DEFAULT_ADAPTER_NAME=NVIDIA` — otherwise a laptop with hybrid
  graphics quietly picks the intel igpu
- **the path registered via `ldconfig`, not `LD_LIBRARY_PATH`** — see below
- **gazebo forced onto the ogre v1 render engine** — see below

### the two traps

**Never set `LD_LIBRARY_PATH` in compose.** It *replaces* the variable rather
than appending, wiping `/opt/ros/humble/lib`. Then `gz_ros2_control` can't
resolve rclcpp, fails to load without printing anything, and you get a running
gazebo with no `controller_manager`, no `/clock`, and a white robot in rviz.
`docker/Dockerfile` registers `/usr/lib/wsl/lib` in `/etc/ld.so.conf.d/`
instead, and `entrypoint.sh` runs `ldconfig` at container start (the directory
is a bind mount, so it doesn't exist at image build time).

**ogre2 does not work on the d3d12 driver.** It calls
`GL3PlusTextureGpu::copyTo`, which mesa's d3d12 backend doesn't implement, so
gazebo throws `Ogre::UnimplementedException` and dies during startup. `ogre` v1
avoids that path entirely. `fetch_hsr.sh` patches
`gazebo_bringup.launch.py` to pass `--render-engine ogre`.

Measured, apartment world, before → after:

| | llvmpipe | d3d12 + ogre v1 |
|---|---|---|
| real-time factor | 0.125 | **0.500** |
| `/joint_states` | 15.0 Hz | **75.5 Hz** |
| `/scan` | 2.2 Hz | **10.2 Hz** |
| gpu utilisation | 0% | 24% |

Check the real-time factor any time the sim feels slow:

```bash
docker compose exec ros2 bash -lc 'ign topic -e -t /stats -n 1 | grep real_time_factor'
```

## the actual robot: HSR in Gazebo

Toyota open-sourced the HSR stack for ROS2 Humble at
[github.com/hsr-project](https://github.com/hsr-project). It uses `gz_ros2_control`
against Ignition Fortress — the same Gazebo the `ros-gz` in our Dockerfile pulls
in — so it drops straight into this container.

Two scripts. The first runs on the host (it's just git), the second inside the
container (it's a build):

```bash
./scripts/fetch_hsr.sh
docker compose exec ros2 /scripts/build_hsr.sh
```

`fetch_hsr.sh` clones 24 hsr-project repos at `-b humble` into
`ros2_ws/src/hsr/`, which is gitignored — upstream code is cloned, never
vendored. It also drops the packages that only make sense on real hardware
(`hsrb_robot_launch`, `tmc_pgr_camera`), because they need SDKs we don't have.

Two of those 24 aren't in toyota's setup_sim guide but you want them anyway:
`hsrb_moveit` (moveit2 planning + the rviz MotionPlanning gui) and
`hsrb_interfaces` (the python api — `ros2 run hsrb_interface_py ihsrb.py` drops
you in a shell where `whole_body.move_to_neutral()` just works).

One thing Toyota's own setup guide gets wrong: `hsrb_gz_ros2_control` depends on
`gz_ros2_control`, and Humble only ever released `ign_ros2_control` to apt. So
`rosdep` can't find it. `fetch_hsr.sh` clones `ros-controls/gz_ros2_control`
from source to fill the hole.

The build is long — ~86 packages of C++, Release mode because HSR's planners
crawl without it.

The apt dependencies are baked into the Dockerfile, so a recreated container
comes up working. If you add repos to `fetch_hsr.sh`, regenerate that list —
the command is in a comment at the top of the block. rosdep still runs in
`build_hsr.sh` as a safety net; it just has nothing left to do.

## when everything goes quiet: /dev/shm

Symptom: gazebo looks fine, but rviz draws a **white robot with no lidar
points**, `ros2 topic list` returns *nothing*, and every controller spawner
dies with `Could not contact service /controller_manager/list_controllers`.

Cause: docker gives `/dev/shm` 64MB by default. fastdds puts a shared-memory
segment there for every participant, and this stack starts 40+ nodes. It runs
out, and DDS discovery collapses **silently** — no error, anywhere. Gazebo is
healthy the entire time, which is exactly what makes it so confusing: `ign
topic -l` shows all 32 topics including the lidar, while the ROS side sees
zero.

Fix is one line in compose, already applied:

```yaml
shm_size: '2gb'
```

Check it any time the graph looks empty:

```bash
docker compose exec ros2 df -h /dev/shm
```

The tell is that it *worked at first* — with few nodes there's enough room, and
it collapses once the full stack comes up.

Then, in a fresh shell:

```bash
ros2 launch hsrb_gazebo_launch hsrb_empty_world.launch.py
```

**Then run the controller spawner.** The world launch spawns controllers with a
10s timeout, which they miss while the sim is still settling — the spawners die
and you get a white robot in rviz (no `/joint_states`) that won't drive
(`omni_base_controller` never activates):

```bash
docker compose exec ros2 /scripts/spawn_controllers.sh
```

`Controller already loaded, skipping load_controller` in that output is
expected. You want all six reading `active` at the end.

Other worlds live in the same package: `hsrb_apartment_world`,
`hsrb_apartment_no_objects_world`, `hsrb_mock_home_world`,
`hsrb_megaweb2015_world`, `hsrb_hcr2013_world`. The `no_objects` variants load
faster and are the ones to reach for when you're debugging the sim rather than
a task.

Drive it around with the teleop that's already in the image:

```bash
docker compose exec ros2 bash
ros2 run teleop_twist_keyboard teleop_twist_keyboard --ros-args -r cmd_vel:=/hsrb/command_velocity
```

## what's where

`docker/` is the image, `ros2_ws/` is the workspace (mounted into the
container, so edits on the host show up live), `scripts/` holds the preflight
check plus the two HSR scripts (also mounted, at `/scripts`), and
`web/index.html` is a one-page ROS2 cheat sheet — open it in a browser when you
forget what `ros2 topic echo` is called. Again.

`ros2_ws/src/` has our own packages: `sanity_check` (python talker/listener +
the gazebo clock bridge) and `testnodes` (the C++ equivalent — `cpp_talker`
publishes to the same `/sanity_ping`, so the python listener should print it
without noticing the difference). Upstream HSR sources land in
`ros2_ws/src/hsr/` and are ignored by git.

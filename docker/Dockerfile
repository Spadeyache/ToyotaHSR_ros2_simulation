# docker file. installs ros2 humble + gazebo + build tools. don't overthink it.
# humble instead of jazzy because that's where the HSR community lives.
FROM osrf/ros:humble-desktop-full

# ros-gz is the gazebo bridge stuff (pairs with gazebo fortress on humble).
# the rest is so colcon doesn't complain.
RUN apt-get update && apt-get install -y \
    ros-humble-ros-gz \
    ros-humble-teleop-twist-keyboard \
    ros-dev-tools \
    python3-colcon-common-extensions \
    git \
    build-essential \
    mesa-utils \
    && rm -rf /var/lib/apt/lists/*

# the HSR stack's apt dependencies, baked in.
#
# rosdep can resolve these at runtime, but it installs into the container's
# writable layer — so every `docker compose up` that recreates the container
# throws them away, and the next launch dies with "package '<x>' not found".
# that bit us three times in one afternoon. baking them into the image means a
# recreated container comes up already working.
#
# regenerate this list after adding repos to fetch_hsr.sh:
#   rosdep install --from-paths /ros2_ws/src -y --ignore-src --simulate \
#     | grep -oE 'apt-get install -y [a-z0-9._+-]+' | awk '{print $NF}' | sort -u
RUN apt-get update && apt-get install -y \
    ipython3 \
    libsdl1.2-dev \
    libsdl-image1.2-dev \
    python3-mock \
    python3-nose \
    python3-pytest-mock \
    python3-serial \
    python3-stl \
    ros-humble-ament-cmake-nose \
    ros-humble-controller-interface \
    ros-humble-controller-manager \
    ros-humble-control-msgs \
    ros-humble-geometric-shapes \
    ros-humble-hardware-interface \
    ros-humble-joint-state-broadcaster \
    ros-humble-joint-state-publisher \
    ros-humble-joint-state-publisher-gui \
    ros-humble-joint-trajectory-controller \
    ros-humble-joy-linux \
    ros-humble-moveit-core \
    ros-humble-moveit-msgs \
    ros-humble-moveit-planners-ompl \
    ros-humble-moveit-ros \
    ros-humble-moveit-ros-perception \
    ros-humble-moveit-ros-visualization \
    ros-humble-moveit-simple-controller-manager \
    ros-humble-nav2-bringup \
    ros-humble-nav2-msgs \
    ros-humble-nav2-rviz-plugins \
    ros-humble-nav2-util \
    ros-humble-pinocchio \
    ros-humble-pointcloud-to-laserscan \
    ros-humble-realtime-tools \
    ros-humble-ros2-control \
    ros-humble-slam-toolbox \
    ros-humble-tf-transformations \
    ros-humble-topic-tools \
    ros-humble-urdfdom-py \
    socat \
    && rm -rf /var/lib/apt/lists/*

# tell the dynamic linker where WSL's gpu libraries live, so mesa can find
# libd3d12.so and use the real GPU instead of falling back to llvmpipe.
#
# do NOT do this with LD_LIBRARY_PATH in compose: that REPLACES the variable,
# wiping /opt/ros/humble/lib, and then gz_ros2_control can't resolve rclcpp and
# silently fails to load — you get a running gazebo with no controller_manager,
# no /clock, and a white robot. ldconfig adds the path without touching it.
# the actual `ldconfig` run happens in entrypoint.sh, because the directory is
# a runtime bind mount and doesn't exist at image build time.
RUN echo "/usr/lib/wsl/lib" > /etc/ld.so.conf.d/wsl-gpu.conf

WORKDIR /ros2_ws

# entrypoint.sh only fires for the container's main process. a second
# terminal via `docker compose exec` skips it entirely, so ros2 goes
# missing there unless we also source from .bashrc.
RUN echo "source /opt/ros/humble/setup.bash" >> /root/.bashrc && \
    echo 'if [ -f /ros2_ws/install/setup.bash ]; then source /ros2_ws/install/setup.bash; fi' >> /root/.bashrc

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
CMD ["bash"]

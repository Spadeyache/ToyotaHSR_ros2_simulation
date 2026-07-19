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
    && rm -rf /var/lib/apt/lists/*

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

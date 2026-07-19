# empty world + a clock bridge. no robot yet — just proving gazebo can talk to ros2.
# check with: ros2 topic echo /clock
import os

from ament_index_python.packages import get_package_share_directory
from launch import LaunchDescription
from launch.actions import IncludeLaunchDescription
from launch.launch_description_sources import PythonLaunchDescriptionSource
from launch_ros.actions import Node


def generate_launch_description():
    ros_gz_sim_share = get_package_share_directory('ros_gz_sim')

    # -r = start unpaused. paused sim publishes a clock that never moves,
    # which looks exactly like a broken bridge. learned that the fun way.
    gazebo = IncludeLaunchDescription(
        PythonLaunchDescriptionSource(
            os.path.join(ros_gz_sim_share, 'launch', 'gz_sim.launch.py')),
        launch_arguments={'gz_args': '-r empty.sdf'}.items(),
    )

    # one-way bridge, gz -> ros. the [ means gz publishes, ros listens.
    clock_bridge = Node(
        package='ros_gz_bridge',
        executable='parameter_bridge',
        arguments=['/clock@rosgraph_msgs/msg/Clock[gz.msgs.Clock'],
        output='screen',
    )

    return LaunchDescription([gazebo, clock_bridge])

# both nodes at once. listener printing incrementing pings = ros2 works.
from launch import LaunchDescription
from launch_ros.actions import Node


def generate_launch_description():
    return LaunchDescription([
        Node(
            package='sanity_check',
            executable='talker',
            output='screen',
        ),
        Node(
            package='sanity_check',
            executable='listener',
            output='screen',
        ),
    ])

import rclpy
from rclpy.node import Node
from std_msgs.msg import String


class Listener(Node):
    # sub. prints whatever shows up on /sanity_ping.
    # if this stays silent, your DDS is broken, not your code.

    def __init__(self):
        super().__init__('listener')
        self.sub = self.create_subscription(
            String, '/sanity_ping', self.on_msg, 10)

    def on_msg(self, msg):
        self.get_logger().info(f'got: {msg.data}')


def main(args=None):
    rclpy.init(args=args)
    node = Listener()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    finally:
        node.destroy_node()
        rclpy.shutdown()


if __name__ == '__main__':
    main()

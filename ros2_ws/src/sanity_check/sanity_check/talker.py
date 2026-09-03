import rclpy
from rclpy.node import Node
from std_msgs.msg import String


class Talker(Node):  # talker is a subclass of Node. talker inherest the Node functions.

    def __init__(self):
        super().__init__('talker')
        self.pub = self.create_publisher(String, '/sanity_ping', 10)
        self.count = 0
        self.timer = self.create_timer(1.0, self.tick)

    def tick(self):
        msg = String()
        msg.data = f'ping {self.count}'
        self.pub.publish(msg)
        self.get_logger().info(f'sent: {msg.data}')
        self.count += 1


def main(args=None):
    rclpy.init(args=args)
    node = Talker()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass  # ctrl-c isn't an error, calm down
    finally:
        node.destroy_node()
        rclpy.shutdown()


if __name__ == '__main__':
    main()

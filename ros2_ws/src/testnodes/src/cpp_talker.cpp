// c++ side of the sanity check. publishes on the same /sanity_ping topic the
// python talker uses, so `ros2 run sanity_check listener` should print these
// without knowing the difference.
#include <chrono>
#include <memory>
#include <string>

#include "rclcpp/rclcpp.hpp"
#include "std_msgs/msg/string.hpp"

using namespace std::chrono_literals;

class CppTalker : public rclcpp::Node
{
public:
  CppTalker()
  : Node("cpp_talker"), count_(0)
  {
    pub_ = create_publisher<std_msgs::msg::String>("/sanity_ping", 10);
    timer_ = create_wall_timer(1s, std::bind(&CppTalker::tick, this));
  }

private:
  void tick()
  {
    auto msg = std_msgs::msg::String();
    msg.data = "cpp ping " + std::to_string(count_++);
    pub_->publish(msg);
    RCLCPP_INFO(get_logger(), "sent: %s", msg.data.c_str());
  }

  rclcpp::TimerBase::SharedPtr timer_;
  rclcpp::Publisher<std_msgs::msg::String>::SharedPtr pub_;
  size_t count_;
};

int main(int argc, char * argv[])
{
  rclcpp::init(argc, argv);
  rclcpp::spin(std::make_shared<CppTalker>());
  rclcpp::shutdown();
  return 0;
}

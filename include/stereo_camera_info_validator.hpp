#ifndef ORBSLAM3_ROS_STEREO_CAMERA_INFO_VALIDATOR_HPP
#define ORBSLAM3_ROS_STEREO_CAMERA_INFO_VALIDATOR_HPP

#include <sensor_msgs/msg/camera_info.hpp>

#include <array>
#include <string>

class StereoCameraInfoValidator
{
public:
    struct ExpectedCameraInfo
    {
        int width;
        int height;
        std::array<double, 4> intrinsics;
    };

    explicit StereoCameraInfoValidator(const std::string& settingsPath);

    bool enabled() const;
    bool validateLeft(const sensor_msgs::msg::CameraInfo& cameraInfo, std::string& error) const;
    bool validateRight(const sensor_msgs::msg::CameraInfo& cameraInfo, std::string& error) const;

private:
    bool validate(const sensor_msgs::msg::CameraInfo& cameraInfo,
                  const ExpectedCameraInfo& expected,
                  std::string& error) const;

    bool enabled_;
    ExpectedCameraInfo left_;
    ExpectedCameraInfo right_;
};

#endif

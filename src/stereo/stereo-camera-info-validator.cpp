#include "stereo_camera_info_validator.hpp"

#include <opencv2/core.hpp>

#include <algorithm>
#include <cmath>
#include <sstream>
#include <stdexcept>

namespace
{
constexpr double kIntrinsicTolerance = 1e-4;

double ReadRequiredDouble(const cv::FileStorage& settings, const std::string& key)
{
    const cv::FileNode node = settings[key];
    if (node.empty()) {
        throw std::runtime_error("DoubleSphere settings is missing required key: " + key);
    }
    return static_cast<double>(node.real());
}

StereoCameraInfoValidator::ExpectedCameraInfo ReadExpectedCamera(
    const cv::FileStorage& settings, const std::string& prefix)
{
    StereoCameraInfoValidator::ExpectedCameraInfo expected;
    expected.width = static_cast<int>(ReadRequiredDouble(settings, "Camera.width"));
    expected.height = static_cast<int>(ReadRequiredDouble(settings, "Camera.height"));
    expected.intrinsics = {{
        ReadRequiredDouble(settings, prefix + ".fx"),
        ReadRequiredDouble(settings, prefix + ".fy"),
        ReadRequiredDouble(settings, prefix + ".cx"),
        ReadRequiredDouble(settings, prefix + ".cy")
    }};
    return expected;
}

bool SameIntrinsic(double observed, double expected)
{
    return std::abs(observed - expected) <=
        std::max(kIntrinsicTolerance, std::abs(expected) * kIntrinsicTolerance);
}
}  // namespace

StereoCameraInfoValidator::StereoCameraInfoValidator(const std::string& settingsPath)
    : enabled_(false)
{
    cv::FileStorage settings(settingsPath, cv::FileStorage::READ);
    if (!settings.isOpened()) {
        throw std::runtime_error("Unable to open settings for CameraInfo validation: " + settingsPath);
    }

    std::string cameraType;
    settings["Camera.type"] >> cameraType;
    if (cameraType != "DoubleSphere") {
        return;
    }

    left_ = ReadExpectedCamera(settings, "Camera1");
    right_ = ReadExpectedCamera(settings, "Camera2");
    enabled_ = true;
}

bool StereoCameraInfoValidator::enabled() const
{
    return enabled_;
}

bool StereoCameraInfoValidator::validateLeft(const sensor_msgs::msg::CameraInfo& cameraInfo,
                                              std::string& error) const
{
    return validate(cameraInfo, left_, error);
}

bool StereoCameraInfoValidator::validateRight(const sensor_msgs::msg::CameraInfo& cameraInfo,
                                               std::string& error) const
{
    return validate(cameraInfo, right_, error);
}

bool StereoCameraInfoValidator::validate(const sensor_msgs::msg::CameraInfo& cameraInfo,
                                         const ExpectedCameraInfo& expected,
                                         std::string& error) const
{
    if (cameraInfo.width != static_cast<uint32_t>(expected.width) ||
        cameraInfo.height != static_cast<uint32_t>(expected.height)) {
        std::ostringstream output;
        output << "image size is " << cameraInfo.width << "x" << cameraInfo.height
               << ", but YAML requires " << expected.width << "x" << expected.height;
        error = output.str();
        return false;
    }

    const std::array<double, 4> observed = {{
        cameraInfo.k[0], cameraInfo.k[4], cameraInfo.k[2], cameraInfo.k[5]
    }};
    const std::array<const char*, 4> names = {{"fx", "fy", "cx", "cy"}};
    for (size_t index = 0; index < observed.size(); ++index) {
        if (!SameIntrinsic(observed[index], expected.intrinsics[index])) {
            std::ostringstream output;
            output << names[index] << " is " << observed[index]
                   << ", but YAML requires " << expected.intrinsics[index];
            error = output.str();
            return false;
        }
    }

    error.clear();
    return true;
}

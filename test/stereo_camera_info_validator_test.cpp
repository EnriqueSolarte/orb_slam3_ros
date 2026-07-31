#include "stereo_camera_info_validator.hpp"

#include <iostream>
#include <string>

namespace
{
sensor_msgs::msg::CameraInfo MakeCameraInfo(uint32_t width, uint32_t height,
                                             double fx, double fy, double cx, double cy)
{
    sensor_msgs::msg::CameraInfo cameraInfo;
    cameraInfo.width = width;
    cameraInfo.height = height;
    cameraInfo.k[0] = fx;
    cameraInfo.k[4] = fy;
    cameraInfo.k[2] = cx;
    cameraInfo.k[5] = cy;
    return cameraInfo;
}
}

int main(int argc, char** argv)
{
    if (argc != 2) {
        std::cerr << "expected DS settings fixture" << std::endl;
        return 2;
    }

    StereoCameraInfoValidator validator(argv[1]);
    if (!validator.enabled()) {
        std::cerr << "DS settings did not enable CameraInfo validation" << std::endl;
        return 1;
    }

    std::string error;
    if (!validator.validateLeft(MakeCameraInfo(640, 480, 300.0, 301.0, 320.0, 240.0), error) ||
        !validator.validateRight(MakeCameraInfo(640, 480, 302.0, 303.0, 319.0, 241.0), error)) {
        std::cerr << "matching CameraInfo was rejected: " << error << std::endl;
        return 1;
    }
    if (validator.validateLeft(MakeCameraInfo(640, 480, 300.0, 301.0, 321.0, 240.0), error) ||
        error.find("cx") == std::string::npos) {
        std::cerr << "intrinsic mismatch was not diagnosed" << std::endl;
        return 1;
    }
    if (validator.validateRight(MakeCameraInfo(640, 481, 302.0, 303.0, 319.0, 241.0), error) ||
        error.find("image size") == std::string::npos) {
        std::cerr << "dimension mismatch was not diagnosed" << std::endl;
        return 1;
    }

    std::cout << "Stereo CameraInfo validator test passed" << std::endl;
    return 0;
}

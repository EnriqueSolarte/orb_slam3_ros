#include "stereo-slam-node.hpp"

#include<opencv2/core/core.hpp>

#include <algorithm>
#include <functional>
#include <stdexcept>

using std::placeholders::_1;
using std::placeholders::_2;

StereoSlamNode::StereoSlamNode(ORB_SLAM3::System* pSLAM, const string &strSettingsFile, const string &strDoRectify)
:   Node("ORB_SLAM3_ROS2"),
    m_SLAM(pSLAM),
    leftCameraInfoValidated_(false),
    rightCameraInfoValidated_(false),
    cameraInfoRejected_(false),
    cameraInfoValidator_(strSettingsFile)
{
    stringstream ss(strDoRectify);
    ss >> boolalpha >> doRectify;

    if (cameraInfoValidator_.enabled() && doRectify) {
        throw std::runtime_error("DoubleSphere stereo requires do_rectify=false; raw images must not be rectified.");
    }

    if (doRectify){

        cv::FileStorage fsSettings(strSettingsFile, cv::FileStorage::READ);
        if(!fsSettings.isOpened()){
            cerr << "ERROR: Wrong path to settings" << endl;
            assert(0);
        }

        cv::Mat K_l, K_r, P_l, P_r, R_l, R_r, D_l, D_r;
        fsSettings["LEFT.K"] >> K_l;
        fsSettings["RIGHT.K"] >> K_r;

        fsSettings["LEFT.P"] >> P_l;
        fsSettings["RIGHT.P"] >> P_r;

        fsSettings["LEFT.R"] >> R_l;
        fsSettings["RIGHT.R"] >> R_r;

        fsSettings["LEFT.D"] >> D_l;
        fsSettings["RIGHT.D"] >> D_r;

        int rows_l = fsSettings["LEFT.height"];
        int cols_l = fsSettings["LEFT.width"];
        int rows_r = fsSettings["RIGHT.height"];
        int cols_r = fsSettings["RIGHT.width"];

        if(K_l.empty() || K_r.empty() || P_l.empty() || P_r.empty() || R_l.empty() || R_r.empty() || D_l.empty() || D_r.empty() ||
                rows_l==0 || rows_r==0 || cols_l==0 || cols_r==0){
            cerr << "ERROR: Calibration parameters to rectify stereo are missing!" << endl;
            assert(0);
        }

        cv::initUndistortRectifyMap(K_l,D_l,R_l,P_l.rowRange(0,3).colRange(0,3),cv::Size(cols_l,rows_l),CV_32F,M1l,M2l);
        cv::initUndistortRectifyMap(K_r,D_r,R_r,P_r.rowRange(0,3).colRange(0,3),cv::Size(cols_r,rows_r),CV_32F,M1r,M2r);
    }

    const std::string leftImageTopic = declare_parameter<std::string>(
        "left_image_topic", "/camera/realsense/infra1/image_rect_raw");
    const std::string rightImageTopic = declare_parameter<std::string>(
        "right_image_topic", "/camera/realsense/infra2/image_rect_raw");
    const std::string leftCameraInfoTopic = declare_parameter<std::string>(
        "left_camera_info_topic", "/camera/realsense/infra1/camera_info");
    const std::string rightCameraInfoTopic = declare_parameter<std::string>(
        "right_camera_info_topic", "/camera/realsense/infra2/camera_info");
    const int syncQueueSize = declare_parameter<int>("sync_queue_size", 10);

    // Use raw this pointer so message_filters does not take ownership of the node (avoids double delete).
    left_sub = std::make_shared<message_filters::Subscriber<ImageMsg> >(this, leftImageTopic);
    right_sub = std::make_shared<message_filters::Subscriber<ImageMsg> >(this, rightImageTopic);

    if (cameraInfoValidator_.enabled()) {
        leftCameraInfoSubscription_ = create_subscription<sensor_msgs::msg::CameraInfo>(
            leftCameraInfoTopic, rclcpp::QoS(1),
            std::bind(&StereoSlamNode::GrabLeftCameraInfo, this, _1));
        rightCameraInfoSubscription_ = create_subscription<sensor_msgs::msg::CameraInfo>(
            rightCameraInfoTopic, rclcpp::QoS(1),
            std::bind(&StereoSlamNode::GrabRightCameraInfo, this, _1));
        RCLCPP_INFO(get_logger(), "DoubleSphere CameraInfo validation enabled");
    } else {
        leftCameraInfoValidated_ = true;
        rightCameraInfoValidated_ = true;
        RCLCPP_INFO(get_logger(), "CameraInfo validation disabled for non-DoubleSphere settings");
    }

    syncApproximate = std::make_shared<message_filters::Synchronizer<approximate_sync_policy> >(
        approximate_sync_policy(std::max(1, syncQueueSize)), *left_sub, *right_sub);
    syncApproximate->registerCallback(&StereoSlamNode::GrabStereo, this);
}

void StereoSlamNode::GrabLeftCameraInfo(const sensor_msgs::msg::CameraInfo::SharedPtr cameraInfo)
{
    if (leftCameraInfoValidated_ || cameraInfoRejected_) {
        return;
    }

    std::string error;
    if (!cameraInfoValidator_.validateLeft(*cameraInfo, error)) {
        cameraInfoRejected_ = true;
        RCLCPP_ERROR(get_logger(), "Left CameraInfo is incompatible with the DS YAML: %s", error.c_str());
        return;
    }
    leftCameraInfoValidated_ = true;
    RCLCPP_INFO(get_logger(), "Left CameraInfo matches the DS YAML");
}

void StereoSlamNode::GrabRightCameraInfo(const sensor_msgs::msg::CameraInfo::SharedPtr cameraInfo)
{
    if (rightCameraInfoValidated_ || cameraInfoRejected_) {
        return;
    }

    std::string error;
    if (!cameraInfoValidator_.validateRight(*cameraInfo, error)) {
        cameraInfoRejected_ = true;
        RCLCPP_ERROR(get_logger(), "Right CameraInfo is incompatible with the DS YAML: %s", error.c_str());
        return;
    }
    rightCameraInfoValidated_ = true;
    RCLCPP_INFO(get_logger(), "Right CameraInfo matches the DS YAML");
}

StereoSlamNode::~StereoSlamNode()
{
    // Stop all threads
    m_SLAM->Shutdown();

    // Save camera trajectory
    m_SLAM->SaveKeyFrameTrajectoryTUM("KeyFrameTrajectory.txt");
}

void StereoSlamNode::GrabStereo(const ImageMsg::SharedPtr msgLeft, const ImageMsg::SharedPtr msgRight)
{
    if (cameraInfoRejected_) {
        return;
    }
    if (!leftCameraInfoValidated_ || !rightCameraInfoValidated_) {
        RCLCPP_WARN_THROTTLE(get_logger(), *get_clock(), 5000,
                             "Waiting for both CameraInfo streams to validate against the DS YAML");
        return;
    }

    // Copy the ros rgb image message to cv::Mat.
    try
    {
        cv_ptrLeft = cv_bridge::toCvShare(msgLeft);
    }
    catch (cv_bridge::Exception& e)
    {
        RCLCPP_ERROR(this->get_logger(), "cv_bridge exception: %s", e.what());
        return;
    }

    // Copy the ros depth image message to cv::Mat.
    try
    {
        cv_ptrRight = cv_bridge::toCvShare(msgRight);
    }
    catch (cv_bridge::Exception& e)
    {
        RCLCPP_ERROR(this->get_logger(), "cv_bridge exception: %s", e.what());
        return;
    }

    if (doRectify){
        cv::Mat imLeft, imRight;
        cv::remap(cv_ptrLeft->image,imLeft,M1l,M2l,cv::INTER_LINEAR);
        cv::remap(cv_ptrRight->image,imRight,M1r,M2r,cv::INTER_LINEAR);
        m_SLAM->TrackStereo(imLeft, imRight, Utility::StampToSec(msgLeft->header.stamp));
    }
    else
    {
        m_SLAM->TrackStereo(cv_ptrLeft->image, cv_ptrRight->image, Utility::StampToSec(msgLeft->header.stamp));
    }
}

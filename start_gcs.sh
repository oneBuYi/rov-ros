#!/bin/bash

# 1. 解决代理导致的本地通信问题
export NO_PROXY=localhost,127.0.0.1

# 2. 加载 ROS 2 基础环境（Humble版本）
source /opt/ros/humble/setup.bash

# 3. 进入你的工作空间并加载自定义环境
cd /home/cat/rov-ros
source install/setup.bash

# 4. 启动上位机
ros2 launch rov_gcs gcs.launch.py

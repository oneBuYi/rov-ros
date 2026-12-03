# ROV ROS2 深度控制系统 — 从零搭建指南

本文档面向从头开始搭建 ROV（水下机器人）ROS2 深度控制系统的开发者，覆盖硬件配置、系统安装、环境搭建、项目构建与运行的完整流程。

---

## 目录

1. [硬件概述](#1-硬件概述)
2. [系统要求](#2-系统要求)
3. [网络问题](#3-网络问题)
4. [ROS2 安装](#4-ros2-安装)
5. [MAVROS 安装](#5-mavros-安装)
6. [cv_bridge 编译安装](#6-cv_bridge-编译安装)
7. [创建工作空间并克隆项目](#7-创建工作空间并克隆项目)
8. [构建项目](#8-构建项目)
9. [硬件连接](#9-硬件连接)

---

## 1. 硬件概述

本系统基于以下硬件平台：

| 硬件 | 型号/说明 |
|------|----------|
| 机载计算机 |  LubanCat4-RK3588（4 GB） |
| 飞控 | Pixhawk（运行 ArduSub 固件） |
| 机体 | BlueROV2 或兼容机架 |
| 连接方式 | Pixhawk 通过串口（USB-TTL）连接至 LubanCat4-RK3588，波特率 115200 |

### 系统数据流

```
Pixhawk/ArduSub → MAVROS → /mavros/global_position/rel_alt（高度）
    → RovDepthCtrlNode（PID 控制器，10 Hz）
    → /rov/depth_ctrl/vertical_pwm（垂直推力指令）
    → RovAdhesionCtrlNode（桥接节点）
    → /mavros/manual_control/send（ManualControl.z）
    → MAVROS → Pixhawk → 电机
```

---

## 2. 系统要求

本系统可运行在以下平台：

| 平台 | 系统 | 说明 |
|------|------|------|
| LubanCat4-RK3588 | Ubuntu 22.04 | 机载计算机 |
| 虚拟机（VMware） | Ubuntu 22.04 | 开发/测试环境 |

### 2.1 LubanCat4-RK3588 烧录 Ubuntu 22.04

LubanCat4-RK3588 官方的镜像资源和烧录教程在线文档网站是https://doc.embedfire.com/linux/rk3588/quick_start/zh/latest/quick_start/flash1_img/flash1_img.html

**手动烧录镜像**

注意：镜像资源在1.1.4linux镜像章节。烧录选择Ubuntu22.04，在4.1.2章节
           检查网线是否正常（重要！）
### 2.2 虚拟机环境（VMware）

如果使用 VMware 虚拟机作为开发环境，需安装 open-vm-tools 以启用剪贴板共享、拖放文件、窗口自适应等功能：

```bash
sudo apt update
sudo apt install -y open-vm-tools open-vm-tools-desktop
```

安装后重启虚拟机使工具生效。

---

## 3. 网络问题

本项目的安装过程需要从境外源（GitHub、sourceforge.net 等）下载文件。如果 Jetson / 虚拟机通过 PC 的 WiFi 共享（NAT）上网，而 PC 上运行了 Clash 等代理软件，设备流量**默认不会经 Clash 代理**（WiFi 共享仅提供普通 NAT，不带透明代理），导致下载卡住。

### 3.1 局域网代理

让设备通过 PC 的局域网代理下载：

```bash
# 1. 在 PC 上确认 Clash 的 HTTP 代理端口（通常为 7897）并开启"允许局域网连接"（Allow LAN）
# 2. 在 PC 上查看局域网 IP（WiFi 共享一般为 192.168.137.1）
#    ipconfig  # Windows
#    ip addr   # Linux
# 3. 在设备上设置代理
# for clash
export http_proxy=http://192.168.137.1:7897
export https_proxy=http://192.168.137.1:7897
export HTTP_PROXY=http://192.168.137.1:7897
export HTTPS_PROXY=http://192.168.137.1:7897
```

之后运行需要联网的命令时，加上 `sudo -E` 保留环境变量：

```bash
sudo -E curl -sSL https://...   # sudo 时保留代理设置
sudo -E bash ./some_script.sh   # 脚本也需要代理
```

如果 PC IP 或端口不同，将 `192.168.137.1:7897` 替换为实际值。

### 3.2 rosdep 清华镜像源

国内网络访问 GitHub 可能超时，导致 `rosdep update` 失败。可使用清华镜像源：

```bash
# 1. 删除旧源（如果失败可跳过）
sudo rm -rf /etc/ros/rosdep/sources.list.d/*

# 2. 重新写入 sources（使用国内镜像）
sudo curl -o /etc/ros/rosdep/sources.list.d/20-default.list \
  https://mirrors.tuna.tsinghua.edu.cn/git/rosdistro/rosdep/sources.list.d/20-default.list

# 3. 修改 rosdep 数据源
sudo mkdir -p /etc/ros/rosdep/sources.cache
export ROSDISTRO_INDEX_URL=https://mirrors.tuna.tsinghua.edu.cn/rosdistro/index-v4.yaml
echo "export ROSDISTRO_INDEX_URL=https://mirrors.tuna.tsinghua.edu.cn/rosdistro/index-v4.yaml" >> ~/.bashrc
source ~/.bashrc

# 4. 再运行
rosdep update
```

---

## 4. ROS2  安装

### 安装教程：https://blog.csdn.net/INosdfgs/article/details/147634901 第二步安装ros-humble-ros-base不是教程里的desktop。

验证：因为安装的是ros-humble-ros-base所以验证用这个指令：echo $ROS_DISTRO 输出humble就行

## 5. MAVROS 安装

MAVROS 是 ROS 与 MAVLink 飞控（如 Pixhawk）之间的通信桥接包。

```bash
sudo apt install -y ros-humble-mavros ros-humble-mavros-extras
```

### 安装 GeographicLib 数据集（MAVROS 依赖）

```bash
# 下载并运行安装脚本
sudo /opt/ros/humble/lib/mavros/install_geographiclib_datasets.sh
验证 ls /usr/share/GeographicLib应该能看到geoids gravity magentic这三个文件
```

---

## 6. cv_bridge 编译安装

LubanCat4-RK3588 的 JetPack 自带 OpenCV 4.2.0（含 CUDA 优化），而 apt 安装的 ros-foxy-cv-bridge 链接的是标准 x86 编译的 OpenCV 版本，ABI 不兼容，需从源码编译。

### 6.1 卸载 apt 版本

```bash
sudo apt remove ros-humble-cv-bridge python3-cv-bridge
```

### 6.2 创建编译工作空间

```bash
mkdir -p ~/cv_bridge_ws/src
cd ~/cv_bridge_ws/src
git clone -b humble https://github.com/ros-perception/vision_opencv.git（这个需要挂梯子）
这些不需要挂梯子用的是镜像但不一定哪一个能用
git clone -b humble https://ghproxy.com/https://github.com/ros-perception/vision_opencv.git（第一个）
git clone -b humble https://ghproxy.net/https://github.com/ros-perception/vision_opencv.git（第二个）当时编译用的这个
git clone -b humble https://hub.gitmirror.com/https://github.com/ros-perception/vision_opencv.git (第三个）
```

### 6.3 修复 OpenCV 4.x 兼容性问题

问题1：`module_opencv3.cpp` 包含了 OpenCV 4 已移除的 C API 头文件：

```bash
nano ~/cv_bridge_ws/src/vision_opencv/cv_bridge/src/module_opencv3.cpp
```

找到：

```cpp
#include "opencv2/core/types_c.h"
```

改为：

```cpp
//#include "opencv2/core/types_c.h"
```

问题2：需要安装colon及其常用的拓展包：
sudo apt update
sudo apt install python3-colcon-common-extensions
验证是否安装完成：
colcon --help
显示正常帮助信息就算安装完成

问题3：安装缺失的 Boost.Python 库
sudo apt update
sudo apt install libboost-python-dev python3-dev

问题4：安装 OpenCV 开发包
sudo apt update
sudo apt install -y libopencv-dev
安装完成后，再次运行 sudo find / -name "OpenCVConfig.cmake" 2>/dev/null，正常就能看到输出了。

问题5：修改cmakelist.text
nano ~/cv_bridge_ws/src/vision_opencv/cv_bridge/CMakeLists.txt
找到第 47 行左右（可以用方向键往下翻），有一句：
find_package(OpenCV 3 REQUIRED)

把 3 删掉，改成：
写成 find_package(OpenCV 4 REQUIRED) 

保存退出（Ctrl + O，回车，Ctrl + X）。

### 6.4 编译安装

```bash
cd ~/cv_bridge_ws
colcon build --packages-select cv_bridge --cmake-args -DOpenCV_DIR=/usr/lib/aarch64-linux-gnu/cmake/opencv4
```
成功后运行source install/setup.bash  这是加载刚刚的环境变量，运行完没反应是正常的
把它加进 .bashrc，一劳永逸
为了避免以后每次打开新终端都要手动 source 一次，建议把它直接写进你的配置文件里（注意这里要单独一行，千万别和之前的 source /opt/ros/humble/setup.bash 连在一行了）：
echo "source ~/cv_bridge_ws/install/setup.bash" >> ~/.bashrc
验证一下
你可以输入下面这句代码，看看系统现在能不能找到 cv_bridge：
ros2 pkg prefix cv_bridge
应该输出/home/cat/cv-bridge-ws/install/cv-bridge


### 6.5 配置环境变量

可以直接复制下面的内容不需要一条一条复制

```bash
# 1. 解决 ARM 平台 TLS 空间不足的问题（如果你之前没加过，可以加）
echo "export LD_PRELOAD=/usr/lib/aarch64-linux-gnu/libGLdispatch.so.0:/usr/lib/aarch64-linux-gnu/libgomp.so.1" >> ~/.bashrc

# 2. 加载 ROS 2 环境（注意：必须是 humble）
echo "source /opt/ros/humble/setup.bash" >> ~/.bashrc

# 3. 加载你刚刚编译好的 cv_bridge（注意顺序：必须在 ROS 之后）
echo "source ~/cv_bridge_ws/install/setup.bash" >> ~/.bashrc

# 4. 使其立即生效
source ~/.bashrc
```



### 6.6 验证

```bash
python3 -c "from cv_bridge import CvBridge; print('ok')"
python3 -c "import cv_bridge; print(cv_bridge.__file__)"
应该输出：ok
         /home/cat/cv_bridge_ws/install/cv_bridge/local/lib/python3.10/dist-packages/cv_bridge/__init__.py
```


## 8. 构建项目

### 8.1 生成 SSL 证书（HTTPS）

远程浏览器访问 Web 上位机时，File System Access API（文件夹选择功能）要求 HTTPS。需要生成自签名证书，**只需生成一次**（有效期 10 年）。

```bash
cd ~/rov-ros
mkdir -p src/rov_gcs/rov_gcs/backend/certs
openssl req -x509 -newkey rsa:2048 \
  -keyout src/rov_gcs/rov_gcs/backend/certs/key.pem \
  -out src/rov_gcs/rov_gcs/backend/certs/cert.pem \
  -days 3650 -nodes \
  -subj "/CN=rov-gcs"
```

> **注意**：`*.pem` 已加入 `.gitignore`，重新 `git clone` 后需重新执行上述命令。`colcon build` 会自动将证书随包安装。

浏览器首次访问 `https://...` 时会提示证书不安全（自签名），点击 **"高级" → "继续访问"** 即可，只需确认一次。

### 8.2 完整构建

```bash
cd ~/ros2_ws

# 确保 ROS2 环境已加载
source /opt/ros/foxy/setup.bash

# 构建 GCS 前端（首次需安装依赖）
cd ~/rov-ros/src/rov_gcs/rov_gcs/frontend
npm install --registry=https://registry.npmmirror.com
npm run build

# 构建所有包
cd ~/ros2_ws
colcon build --paths ~/rov-ros/src/*

# 构建成功后加载工作空间
source install/setup.bash
```

### 8.3 单独构建某个包

```bash
# 先构建消息包
colcon build --paths ~/rov-ros/src/rov_msgs

# 再构建控制包
colcon build --paths ~/rov-ros/src/rov_control

# 构建启动包
colcon build --paths ~/rov-ros/src/rov_bringup

# 构建地面站包
colcon build --paths ~/rov-ros/src/rov_gcs
```

### 8.4 清理并重新构建

```bash
rm -rf build/ install/ log/
colcon build --paths ~/rov-ros/src/*
source install/setup.bash
```

---

## 9. 硬件连接

### 9.1 Pixhawk 与 LubanCat4-RK3588 连接

Pixhawk 通过 **TELEM2** 串口连接至 LubanCat4-RK3588：

```
Pixhawk TELEM2       LubanCat4-RK3588（J41 排针）
  TX  ─────────────────→  RX（Pin 10，UART2 RX）
  RX  ─────────────────→  TX（Pin 8，UART2 TX）
  GND ─────────────────→  GND（Pin 6）
```

### 9.2 配置串口设备

```bash
# 查看串口设备
ls -la /dev/tty*

# 创建 udev 规则，使 Pixhawk 串口固定为 /dev/pixhawk
sudo vim /etc/udev/rules.d/99-pixhawk.rules
```

添加以下内容（将 `idVendor` 和 `idProduct` 替换为实际值，可通过 `lsusb` 查看）：

```
SUBSYSTEM=="tty", ATTRS{idVendor}=="0403", ATTRS{idProduct}=="6001", SYMLINK+="pixhawk", MODE="0666"
```

```bash
# 重新加载 udev 规则
sudo udevadm control --reload-rules
sudo udevadm trigger

# 添加当前用户到 dialout 组，使串口可访问
sudo usermod -a -G dialout $USER
# 注销并重新登录使生效
```

### 9.3 验证串口通信

```bash
# 拔出再插入 Pixhawk USB 线，检查设备是否出现
ls -la /dev/pixhawk
# 应显示: lrwxrwxrwx ... /dev/pixhawk -> ttyUSB0
```

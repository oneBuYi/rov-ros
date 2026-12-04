# 常用命令速查

 **《ROV 上位机部署与marros配置操作说明》**。

---

# ROV 上位机部署与配置操作说明

**适用设备**：LubanCat 4 (RK3588) / Ubuntu 22.04 / ROS 2 Humble
**默认工作空间**：`/home/cat/rov-ros`
**用户名**：`cat`

---

## 任务一：Node.js 环境配置与前端构建
**目的**：准备前端构建环境，并编译 Vue 代码。

### 步骤：
1. **安装 NVM（Node 版本管理器）**：
   ```bash
   curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
   source ~/.bashrc
   ```
2. **安装 Node.js LTS 版本**：
   ```bash
   nvm install --lts
   nvm alias default 'lts/*'
   ```
3. **设置 NPM 镜像（可选，需代理时可不设）**：
   ```bash
   npm config set registry https://registry.npmmirror.com
   ```
4. **编译前端代码**：
   ```bash
   cd ~/rov-ros/src/rov_gcs/rov_gcs/frontend
   npm install
   npm run build
   ```

---

## 任务二：ROS 2 工作空间编译
**目的**：将前端生成的 `dist` 静态文件同步至 ROS 2 的 `install` 目录。

### 步骤：
1. **回到工作空间根目录**：
   ```bash
   cd ~/rov-ros
   ```
2. **执行 colcon 编译（使用软链接模式，方便调试）**：
   ```bash
   colcon build --packages-select rov_gcs --symlink-install
   ```
3. **加载环境变量**：
   ```bash
   source install/setup.bash
   ```

---

## 任务三：Web 上位机 Python 依赖安装
**目的**：安装 FastAPI 和 Uvicorn，解决后端启动报错问题。

### 步骤：
1. **绕过代理直连官方源安装依赖**：
   ```bash
   unset http_proxy https_proxy all_proxy
   pip3 install fastapi "uvicorn[standard]" -i https://pypi.org/simple --no-proxy
   ```

---

## 任务四：飞控硬件连接 (MAVROS)
**目的**：解决飞控串口权限问题，并正确启动 MAVROS 节点。

### 步骤：
1. **解决串口权限（永久生效）**：
   ```bash
   sudo usermod -aG dialout cat
   ```
   > **注意**：执行后必须彻底重启板子或重新登录 SSH 才会生效。
   > 临时生效可用 `sudo chmod 666 /dev/ttyACM0`。
2. **启动 MAVROS 节点**（指定端口和波特率）：
   ```bash
   ros2 run mavros mavros_node --ros-args -p fcu_url:="serial:///dev/ttyACM0:115200" -p gcs_url:="udp-b://@0.0.0.0:14551" -p system_id:=255 -p component_id:=190
   ```

---

## 任务五：解决代理干扰与网络通信
**目的**：解决后端 `gcs_backend` 提示 `rosbridge not available` 的报错。

### 步骤：
1. **在启动上位机前，必须清空终端代理**：
   ```bash
   unset http_proxy https_proxy all_proxy
   export NO_PROXY=localhost,127.0.0.1
   ```
2. **VS Code 端口转发访问**：直接访问 VS Code 自动转发的 `http://localhost:8000`。
3. **局域网 IP 访问**：确保电脑浏览器没有开启全局代理，或者将 `192.168.137.x` 加入代理白名单。

---

## 任务六：生成 HTTPS 证书（安全上下文）
**目的**：为了支持上位机的“文件系统访问（如选文件夹）”功能，必须使用 HTTPS。

### 步骤：
1. **生成自签名证书**（有效期10年）：
   ```bash
   cd ~/rov-ros
   mkdir -p src/rov_gcs/rov_gcs/backend/certs
   openssl req -x509 -newkey rsa:2048 \
     -keyout src/rov_gcs/rov_gcs/backend/certs/key.pem \
     -out src/rov_gcs/rov_gcs/backend/certs/cert.pem \
     -days 3650 -nodes \
     -subj "/CN=rov-gcs"
   ```
2. **确认证书是否生成**。
ls -l ~/rov-ros/src/rov_gcs/rov_gcs/backend/certs/
如果看到文件说明没问题
3. **浏览器访问**：输入 `https://192.168.137.100:8000`，点击“高级” -> “继续前往”。

---

## 任务七：配置开机自启动（Systemd 守护进程）
**目的**：板子通电连网后，自动在后台启动上位机服务，无需手动敲命令。

### 步骤：
1. **创建启动脚本 `/home/cat/start_gcs.sh`**：
   ```bash
   cat << 'EOF' > /home/cat/start_gcs.sh
   #!/bin/bash
   export NO_PROXY=localhost,127.0.0.1
   source /opt/ros/humble/setup.bash
   cd /home/cat/rov-ros
   source install/setup.bash
   ros2 launch rov_gcs gcs.launch.py
   EOF
   chmod +x /home/cat/start_gcs.sh
   ```
2. **创建系统服务文件 `/etc/systemd/system/rov_gcs.service`**：
   ```bash
   sudo tee /etc/systemd/system/rov_gcs.service > /dev/null << 'EOF'
   [Unit]
   Description=ROV GCS Web Application
   After=network.target

   [Service]
   Type=simple
   User=cat
   WorkingDirectory=/home/cat/rov-ros
   ExecStart=/home/cat/start_gcs.sh
   Restart=on-failure
   RestartSec=5

   [Install]
   WantedBy=multi-user.target
   EOF
   ```
3. **激活并启动服务**：
   ```bash
   sudo systemctl daemon-reload
   sudo systemctl enable rov_gcs.service
   sudo systemctl start rov_gcs.service
   ```

---


## 💡 附：日常维护与排错速查表

| 场景 | 操作命令 |
| :--- | :--- |
| **查看服务状态** | `sudo systemctl status rov_gcs.service` |
| **重启上位机服务**（修改前端或代码后） | `sudo systemctl restart rov_gcs.service` |
| **停止服务** | `sudo systemctl stop rov_gcs.service` |
| **查看实时后台报错日志** | `journalctl -u rov_gcs.service -f` |
| **临时清理代理** | `unset http_proxy https_proxy all_proxy` |
| **给串口临时赋权** | `sudo chmod 666 /dev/ttyACM0` |

*(以后遇到问题，对照这个文档排查，90%的坑都能直接避开！)*
### 单独启动各个组件

```bash
# MAVROS 飞控通信桥接（串口 Pixhawk，UDP 地面站）
ros2 run mavros mavros_node --ros-args -p fcu_url:=/dev/pixhawk:115200 -p gcs_url:="udp-b://@0.0.0.0:14551" -p system_id:=255 -p component_id:=190

# rosbridge WebSocket 服务（端口 9090）
ros2 run rosbridge_server rosbridge_websocket --ros-args -p port:=9090 -p address:=0.0.0.0

# 深度 PID 控制节点
ros2 run rov_control depth_ctrl_node

# 推力桥接节点（将控制指令转发至 MAVROS）
ros2 run rov_control adhesion_ctrl_node

# GCS 后端（FastAPI，端口 8000）
ros2 run rov_gcs gcs_backend

# 网格监测节点（泳池网格定位）
ros2 run rov_grid grid_monitor_node --ros-args --params-file src/rov_grid/config/pool_wall_grid.yaml

# 相机发布节点（MJPEG 直通，默认 /dev/video0 640x480 15fps）
ros2 run rov_sensor camera_pub_node

# UGPS 桥接节点（UDP→UART NMEA 过滤转发，默认 :52120→/dev/ttyTHS1 38400）
ros2 run rov_sensor ugps_bridge_node

# 快速启动 Web 上位机（rosbridge + uvicorn，不使用 launch）
ros2 run rosbridge_server rosbridge_websocket --ros-args -p port:=9090 -p address:=0.0.0.0 &
python3 -m uvicorn rov_gcs.backend.main:app --host 0.0.0.0 --port 8000
```

## 调试

```bash
# 查看话题列表
ros2 topic list

# 查看话题内容
# 当前相对高度（m）
ros2 topic echo /mavros/global_position/rel_alt
# MAVROS 连接状态
ros2 topic echo /mavros/state
# 深度 PID 输出
ros2 topic echo /rov/depth_ctrl/pid_output
# 定深状态
ros2 topic echo /rov/depth_ctrl/status_hold
# 航向 PID 输出
ros2 topic echo /rov/heading_ctrl/pid_output
# 定航状态
ros2 topic echo /rov/heading_ctrl/status_hold
# 摇杆指令输入
ros2 topic echo /rov/joystick_ctrl/cmd
# 发送至飞控的控制指令
ros2 topic echo /mavros/manual_control/send
# 网格行数/列数
ros2 topic echo /rov/grid/rows
ros2 topic echo /rov/grid/cols
# 网格当前行/列
ros2 topic echo /rov/grid/current_row
ros2 topic echo /rov/grid/current_col
# 网格目标行/列
ros2 topic echo /rov/grid/target_row
ros2 topic echo /rov/grid/target_col
# 是否到达目标网格
ros2 topic echo /rov/grid/in_target
# 相机图像
ros2 topic echo /rov/camera/image_raw/compressed

# 查看 service 列表
ros2 service list

# 设置深度目标（单位：米）
ros2 service call /rov/depth_ctrl/set_target rov_msgs/srv/SetTarget "{target: 2.0}"

# 切换深度保持
ros2 service call /rov/depth_ctrl/toggle_hold std_srvs/srv/Trigger

# 通过 adhesion_ctrl 切换深度保持
ros2 service call /rov/adhesion_ctrl/toggle_depth std_srvs/srv/Trigger

# 通过 adhesion_ctrl 切换航向保持
ros2 service call /rov/adhesion_ctrl/toggle_heading std_srvs/srv/Trigger

# 设定航向目标（单位：度）
ros2 service call /rov/heading_ctrl/set_target rov_msgs/srv/SetTarget "{target: 180.0}"

# 切换航向保持
ros2 service call /rov/heading_ctrl/toggle_hold std_srvs/srv/Trigger

# 设定网格目标（row, col）
ros2 service call /rov/grid/set_grid_target rov_msgs/srv/SetGridTarget "{row: 1, col: 2}"
```

## Web API

```bash
# 获取遥测快照
curl -k https://192.168.137.100:8000/api/telemetry

# 设定目标深度（m）
curl -k -X POST https://192.168.137.100:8000/api/depth/set_target -H 'Content-Type: application/json' -d '{"target": 2.0}'

# 切换定深
curl -k -X POST https://192.168.137.100:8000/api/depth/hold

# 设定目标航向（度）
curl -k -X POST https://192.168.137.100:8000/api/heading/set_target -H 'Content-Type: application/json' -d '{"target": 180}'

# 切换定航
curl -k -X POST https://192.168.137.100:8000/api/heading/hold

# WebSocket 测试（需安装 wscat: npm i -g wscat）
wscat -c wss://192.168.137.100:8000/ws
```

## 浏览器单独获取视频

`/api/video/stream` 返回 MJPEG 流（`multipart/x-mixed-replace`），无需前端界面即可在各种场景下获取视频。

### 方式一：浏览器直接打开

在浏览器地址栏输入以下 URL，即可看到实时视频流：

```
https://192.168.137.100:8000/api/video/stream
```

> 首次访问 HTTPS 自签名证书会有安全警告，点击"高级"→"继续访问"即可。

### 方式二：HTML `<img>` 标签嵌入

```html
<img src="https://192.168.137.100:8000/api/video/stream"
     alt="ROV Video Stream"
     style="width: 640px; height: 480px;" />
```

> 浏览器 `<img>` 标签原生支持 MJPEG 流，无需 JavaScript 或 WebSocket。

### 方式三：命令行工具

```bash
# wget 拉取单帧 JPEG（配合 --no-check-certificate 跳过证书验证）
wget --no-check-certificate -O frame.jpg https://192.168.137.100:8000/api/video/stream

# ffplay 实时播放
ffplay -f mjpeg https://192.168.137.100:8000/api/video/stream

# curl 持续拉取 MJPEG 流
curl -k -N https://192.168.137.100:8000/api/video/stream
```

### 方式四：Python 脚本获取

```python
import requests

# 获取单帧（MJPEG 流会持续返回数据，设置 stream=True 手动读取第一帧）
resp = requests.get("https://192.168.137.100:8000/api/video/stream",
                    stream=True, verify=False)
boundary = b"--frame\r\n"
chunks = resp.iter_content(chunk_size=1024)
body = b""
for chunk in chunks:
    body += chunk
    if b"\r\n\r\n" in body and body.startswith(boundary):
        # 去掉 boundary 和 headers，剩余部分是 JPEG 数据
        _, jpeg_data = body.split(b"\r\n\r\n", 1)
        jpeg_data = jpeg_data.rsplit(b"\r\n", 1)[0]
        with open("frame.jpg", "wb") as f:
            f.write(jpeg_data)
        break
```


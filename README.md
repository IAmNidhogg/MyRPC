# rpc-tutorial

一个基于 C++17 的轻量级 RPC 学习项目，包含：

- RPC 协议封装（请求/响应序列化）
- 服务注册与发现（ZooKeeper）
- 可插拔负载均衡（随机/轮询/权重）
- 网络通信（epoll/kqueue 事件循环）
- 线程池异步处理
- 压测脚本与压测客户端

---

## 目录结构

```text
rpc-tutorial/
├── config/                  # 运行时配置
│   ├── rpc_server.json
│   ├── rpc_client.json
│   └── servers.json
├── protos/                  # protobuf 定义及生成文件
├── rpc_src/                 # 核心源码
│   ├── core/                # server/client 入口与核心逻辑
│   ├── network/             # socket/connection/message loop
│   ├── conn_balancer/       # ZooKeeper连接与负载均衡
│   ├── load_config/         # 配置加载
│   ├── protocol/            # RPC 协议结构
│   ├── service/             # 服务管理
│   ├── thread_pool/         # 线程池
│   └── tools/               # 压测客户端
├── rpc_build.sh             # 一键构建脚本
├── stress_test.sh           # 压测脚本
└── CMakeLists.txt
```

---

## 依赖与环境

推荐环境：

- Linux（本文按 Ubuntu 描述）
- CMake >= 3.10
- GCC/G++（支持 C++17）
- vcpkg
- ZooKeeper 服务（运行时）

建议先安装/确认：

- `protobuf`
- `nlohmann-json`
- `spdlog`
- `zstd`
- `cryptopp`
- `absl`
- `zookeeper[sync]`

### 关键说明：ZooKeeper 的 sync 特性

本项目使用了 ZooKeeper C API 中的同步接口（如 `zoo_get`、`zoo_exists`、`zoo_create`）。  
因此 vcpkg 必须安装 `sync` feature：

```bash
~/vcpkg/vcpkg install "zookeeper[sync]:x64-linux" --recurse
```

如果不带 `sync`，通常会在链接阶段报：

- `undefined reference to zoo_get`
- `undefined reference to zoo_exists`
- `undefined reference to zoo_create`

---

## 构建

### 一键构建（推荐）

```bash
./rpc_build.sh
```

脚本会做两件事：

1. 使用 vcpkg 内的 `protoc` 重新生成 `protos/*.pb.h/*.pb.cc`
2. 通过 CMake + vcpkg toolchain 编译全部目标

产物在 `build/`：

- `rpc_server`
- `rpc_client`
- `stress_test_client`

### 手动构建（可选）

```bash
mkdir -p build
cd build
cmake .. -DCMAKE_BUILD_TYPE=Debug -DCMAKE_TOOLCHAIN_FILE="$HOME/vcpkg/scripts/buildsystems/vcpkg.cmake"
cmake --build . -j"$(nproc)"
```

---

## 运行流程

### 1) 启动 ZooKeeper 服务

示例（系统安装路径）：

```bash
sudo /usr/share/zookeeper/bin/zkServer.sh start
sudo /usr/share/zookeeper/bin/zkServer.sh status
```

可选：进入 CLI 查看节点

```bash
sudo /usr/share/zookeeper/bin/zkCli.sh -server localhost:2181
# 在 zkCli 里输入 quit 退出
```

> `quit` 只退出 `zkCli`，不会停止 ZooKeeper 服务进程。

### 2) 启动 RPC 服务端

```bash
cd build
./rpc_server
```

看到类似日志表示启动成功：

- `Server starting, listening on 0.0.0.0:8989`
- `Message cycle loop started`

### 3) 启动 RPC 客户端（可选功能验证）

另开一个终端：

```bash
cd build
./rpc_client
```

---

## 压测

### 快速压测

```bash
./stress_test.sh
```

默认参数：

- 并发客户端：10
- 每客户端请求：100

### 自定义压测

```bash
./stress_test.sh -c 50 -r 200
./stress_test.sh -c 20 -t 120
```

参数说明：

- `-c, --clients` 并发客户端数
- `-r, --requests` 每客户端请求数
- `-t, --time` 运行时长（秒，优先于 requests 模式）
- `-h, --host` 目标地址（默认 127.0.0.1）
- `-p, --port` 目标端口（默认 8989）

---

## 配置说明

### `config/rpc_server.json`

关键字段：

- `servers_ip` / `servers_port`：服务监听地址与端口
- `max_connections`：监听队列上限
- `timeout`：socket 超时（ms）
- `scheduler.zk_host` / `scheduler.zk_port`：ZooKeeper 地址
- `thread_pool`：线程池核心配置

### `config/rpc_client.json`

关键字段：

- `zk_host` / `zk_port`：服务发现依赖的 ZooKeeper
- `zk_namespace`：服务节点路径
- `timeout_ms`：客户端读取响应超时（ms）
- `retry_times`：连接重试次数

---

## 近期稳定性修复说明

为解决压测中“部分请求成功后大量超时/卡住”的问题，项目做过以下关键修复：

1. **非阻塞写 EAGAIN 处理**
   - 文件：`rpc_src/network/connection.cpp`
   - 作用：避免写半包/误判发送成功导致客户端读超时。

2. **客户端坏连接识别与恢复**
   - 文件：`rpc_src/core/rpc_client.h`、`rpc_src/core/rpc_client.cpp`
   - 作用：响应读取失败后及时标记断线并触发后续重连。

3. **请求失败后单次自动重试**
   - 文件：`rpc_src/core/rpc_client.h`
   - 作用：提升瞬时抖动场景下的成功率。

4. **线程池未定义行为修复**
   - 文件：`rpc_src/thread_pool/thread_pool.cpp`
   - 作用：修复 `priority_queue::top()` 的不安全移动，降低崩溃风险。

---

## 常见问题排查

### 1) CMake 找不到 ZooKeeper

检查：

- 是否使用 vcpkg toolchain
- 是否安装 `zookeeper[sync]`
- `CMakeLists.txt` 是否兼容 `zookeeper`/`unofficial-zookeeper` target

### 2) `load config failed: ../config/rpc_server.json`

不一定是配置文件缺失，常见是配置初始化中的 ZooKeeper 连接失败。  
优先看前面日志是否有：

- `Connection refused`
- `Failed to initialize zk conn handler`

### 3) `Address already in use`

说明端口被占用（例如 8989）：

```bash
ss -lntp | awk '$4 ~ /:8989$/ {print}'
```

停掉旧进程后再启动服务端。

### 4) 压测“看起来卡住”

常见原因是客户端在等待每个请求超时（例如 3s），不是死锁。  
看 `stress_test_results.txt` 里的错误是否为 `read timeout`，再结合 `timeout_ms` 估算总耗时。

---

## 开发建议

- 日志级别高（大量 INFO）会影响压测结果，压测时建议降低日志量。
- 关注“单次结果”之外的“多轮统计”（成功率、P99、波动区间）。
- 修改网络层后优先做小规模回归：`-c 2 -r 20`，再放大到高并发。

---

## License

本项目用于学习与实验目的，具体授权策略请按仓库维护者要求执行。

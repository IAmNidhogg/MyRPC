# 线程池集成指南

## 概述

本指南介绍如何在CookRPC项目中使用已实现的线程池来提高性能和并发处理能力。

## 线程池组件

### 核心文件
- `rpc_src/thread_pool/thread_pool.h` - 主线程池类定义
- `rpc_src/thread_pool/thread_pool.cpp` - 线程池实现
- `rpc_src/thread_pool/thread_pool_singleton.h` - 线程池单例模式
- `rpc_src/thread_pool/thread_pool_singleton.cpp` - 单例实现

### 主要功能
1. **任务优先级支持** - 支持HIGH、NORMAL、LOW三种优先级
2. **异步任务执行** - 返回std::future用于获取结果
3. **批量任务处理** - 支持批量提交任务
4. **线程池状态管理** - 支持暂停、恢复、优雅关闭
5. **统计信息** - 提供任务执行统计和性能监控

## 集成点

### 1. 服务请求处理 (ServiceManager)

**新增异步方法:**
```cpp
// 异步处理单个RPC请求
std::future<bool> HandleRpcRequestAsync(const std::string &service_name,
                                       const std::string &method_name,
                                       const std::string &args,
                                       std::shared_ptr<std::string> result);

// 批量异步处理RPC请求  
std::vector<std::future<bool>> HandleBatchRpcRequests(
    const std::vector<std::tuple<std::string, std::string, std::string, 
                                std::shared_ptr<std::string>>>& requests);

// 获取线程池统计信息
meeting_ctrl::ThreadPool::Stats GetThreadPoolStats() const;
```

### 2. 网络消息处理 (MessageCycle)

**新增异步处理方法:**
```cpp
// 异步处理RPC请求
void HandleRpcRequestAsync(const std::shared_ptr<Connection> &conn,
                         const RpcRequest &request);

// 内部同步处理方法(在线程池中执行)
void HandleRpcRequestSync(const std::shared_ptr<Connection> &conn,
                        const RpcRequest &request);
```

## 使用方式

### 基本使用

```cpp
#include "thread_pool/thread_pool_singleton.h"

// 1. 初始化线程池(通常在main函数中)
if (!meeting_ctrl::ThreadPoolSingleton::init(std::thread::hardware_concurrency() * 2)) {
    LOG_WARN("ThreadPool already initialized");
}

// 2. 提交任务
auto future = meeting_ctrl::ThreadPoolSingleton::getInstance().enqueue(
    meeting_ctrl::TaskPriority::HIGH,
    [](int value) { return value * 2; },
    42
);

// 3. 获取结果
int result = future.get();
```

### 在RPC服务中的使用

```cpp
// 异步处理RPC请求
auto result = std::make_shared<std::string>();
auto future = ServiceManager::GetInstance().HandleRpcRequestAsync(
    "TestService",
    "TestMethod", 
    args,
    result
);

// 处理结果
bool success = future.get();
if (success) {
    LOG_INFO("RPC request processed successfully: {}", *result);
}
```

### 批量处理示例

```cpp
// 准备批量请求
std::vector<std::tuple<std::string, std::string, std::string, 
                      std::shared_ptr<std::string>>> requests;

for (int i = 0; i < 10; ++i) {
    auto result = std::make_shared<std::string>();
    requests.emplace_back("Service" + std::to_string(i), "Method", "args", result);
}

// 批量提交
auto futures = ServiceManager::GetInstance().HandleBatchRpcRequests(requests);

// 等待所有完成
for (auto& future : futures) {
    bool success = future.get();
    // 处理结果...
}
```

## 配置和优化

### 线程数量配置

```cpp
// 根据CPU核心数配置
size_t thread_count = std::thread::hardware_concurrency();

// 对于IO密集型应用，可以增加线程数
size_t io_intensive_threads = std::thread::hardware_concurrency() * 2;

// 对于CPU密集型应用，通常等于核心数
size_t cpu_intensive_threads = std::thread::hardware_concurrency();

// 初始化
meeting_ctrl::ThreadPoolSingleton::init(thread_count);
```

### 任务优先级策略

```cpp
// 高优先级：关键业务逻辑、用户请求
meeting_ctrl::TaskPriority::HIGH

// 普通优先级：一般业务处理
meeting_ctrl::TaskPriority::NORMAL  

// 低优先级：后台任务、清理工作
meeting_ctrl::TaskPriority::LOW
```

### 监控和统计

```cpp
// 获取线程池统计信息
auto stats = meeting_ctrl::ThreadPoolSingleton::getInstance().get_stats();

LOG_INFO("ThreadPool Stats - Completed: {}, Failed: {}, Active: {}, Avg Time: {}ms",
         stats.tasks_completed,
         stats.tasks_failed, 
         stats.active_threads,
         stats.avg_task_time_ms);

// 获取队列大小
size_t queue_size = meeting_ctrl::ThreadPoolSingleton::getInstance().queue_size();
LOG_INFO("Current queue size: {}", queue_size);
```

## 最佳实践

### 1. 初始化时机
- 在应用启动时初始化线程池
- 确保在提交任务前线程池已初始化
- 只初始化一次（单例模式）

### 2. 任务设计
- 避免长时间运行的任务阻塞线程池
- 对于可能抛异常的任务，确保异常被正确处理
- 合理使用任务优先级

### 3. 资源管理
- 在应用关闭时优雅关闭线程池
- 监控线程池状态和队列大小
- 根据负载调整线程数量

### 4. 错误处理
```cpp
try {
    auto future = meeting_ctrl::ThreadPoolSingleton::getInstance().enqueue(
        meeting_ctrl::TaskPriority::NORMAL,
        []() { 
            // 可能抛异常的任务
            throw std::runtime_error("Task failed");
        }
    );
    
    future.get(); // 会重新抛出异常
} catch (const std::exception& e) {
    LOG_ERROR("Task execution failed: {}", e.what());
}
```

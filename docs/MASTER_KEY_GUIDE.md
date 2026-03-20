# CookRPC 主密钥配置指南

## 📋 概述

CookRPC 使用双重加密机制保护数据传输，主密钥是整个安全体系的核心。本指南详细说明如何安全地生成、配置和管理主密钥。

## 🔐 主密钥的作用

```
┌─────────────┐    Session Key     ┌──────────────┐
│ Original    │ ──────────────→   │ Encrypted    │
│ Data        │    Encryption     │ Data         │
└─────────────┘                   └──────────────┘
      ↑                                  │
      │                                  ↓
┌─────────────┐    Master Key      ┌──────────────┐
│ Session     │ ──────────────→   │ Encrypted    │
│ Key         │    Encryption     │ Session Key  │
└─────────────┘                   └──────────────┘
   (Random)                          (Transmitted)
```

- **会话密钥加密**：每次通信生成随机会话密钥，用于加密实际数据
- **主密钥加密**：使用主密钥加密会话密钥，保护会话密钥不被泄露
- **双重保护**：即使一层被破解，另一层仍能提供保护

## 🛠️ 生成主密钥

### 方法1：使用提供的生成工具（推荐）

```bash
# 1. 编译密钥生成工具
cd tools
make

# 2. 生成32字符的强密钥
./generate_master_key -l 32 -o master_key.txt

# 3. 查看生成的密钥
cat master_key.txt
```

### 方法2：使用系统工具

```bash
# Linux/macOS - 生成32字节随机密钥
openssl rand -base64 32 > master_key.txt

# 或者使用urandom
head -c 32 /dev/urandom | base64 > master_key.txt

# 或者使用UUID组合（较简单但强度稍低）
echo "$(uuidgen)$(uuidgen)" | tr -d '-' > master_key.txt
```

### 方法3：在线生成（仅用于测试）

```bash
# 注意：生产环境不要使用在线工具！
curl -s "https://api.random.org/json-rpc/2/invoke" \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"generateStrings","params":{"apiKey":"00000000-0000-0000-0000-000000000000","n":1,"length":32,"characters":"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"},"id":1}' \
  | jq -r '.result.random.data[0]' > master_key.txt
```

## ⚙️ 配置主密钥

CookRPC 按以下优先级查找主密钥：

### 优先级1：环境变量（推荐用于生产环境）

```bash
# 设置环境变量
export COOKRPC_MASTER_KEY="your_generated_master_key_here"

# 验证设置
echo $COOKRPC_MASTER_KEY

# 添加到系统启动脚本（Ubuntu/Debian）
echo 'export COOKRPC_MASTER_KEY="your_key"' >> /etc/environment

# 添加到用户配置
echo 'export COOKRPC_MASTER_KEY="your_key"' >> ~/.bashrc
```

### 优先级2：项目配置文件（开发环境）

```bash
# 创建项目配置目录
mkdir -p config

# 保存密钥到配置文件
echo "your_master_key_here" > config/master_key.txt

# 设置安全权限
chmod 600 config/master_key.txt
```

### 优先级3：系统配置文件（生产环境）

```bash
# 创建系统配置目录
sudo mkdir -p /etc/cookrpc

# 保存密钥
sudo echo "your_master_key_here" > /etc/cookrpc/master_key

# 设置严格权限
sudo chmod 600 /etc/cookrpc/master_key
sudo chown root:root /etc/cookrpc/master_key
```

### 优先级4：用户配置文件

```bash
# 创建用户配置目录
mkdir -p ~/.cookrpc

# 保存密钥
echo "your_master_key_here" > ~/.cookrpc/master_key

# 设置安全权限
chmod 600 ~/.cookrpc/master_key
```

## 🚀 部署方案

### 方案1：Docker 环境

```dockerfile
# Dockerfile
FROM ubuntu:20.04

# 通过环境变量传递密钥
ENV COOKRPC_MASTER_KEY=""

COPY your_app /app/
WORKDIR /app

CMD ["./your_cookrpc_app"]
```

```bash
# 部署时传递密钥
docker run -e COOKRPC_MASTER_KEY="$(cat master_key.txt)" your_app
```

### 方案2：Kubernetes 环境

```yaml
# secret.yaml
apiVersion: v1
kind: Secret
metadata:
  name: cookrpc-master-key
type: Opaque
data:
  # base64编码的密钥
  master_key: <base64_encoded_key>
```

```yaml
# deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cookrpc-app
spec:
  template:
    spec:
      containers:
      - name: app
        image: your_app:latest
        env:
        - name: COOKRPC_MASTER_KEY
          valueFrom:
            secretKeyRef:
              name: cookrpc-master-key
              key: master_key
```

### 方案3：系统服务

```bash
# 1. 生成密钥
./generate_master_key -l 32 -o /etc/cookrpc/master_key

# 2. 设置权限
sudo chmod 600 /etc/cookrpc/master_key
sudo chown cookrpc:cookrpc /etc/cookrpc/master_key

# 3. 创建系统服务
sudo tee /etc/systemd/system/cookrpc.service > /dev/null <<EOF
[Unit]
Description=CookRPC Service
After=network.target

[Service]
Type=simple
User=cookrpc
ExecStart=/usr/local/bin/cookrpc_server
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

# 4. 启动服务
sudo systemctl enable cookrpc
sudo systemctl start cookrpc
```

## 🔒 安全最佳实践

### 1. 密钥强度要求

- **最小长度**：16字符
- **推荐长度**：32字符或更长
- **字符集**：包含大小写字母、数字和特殊字符
- **随机性**：使用硬件随机数生成器

### 2. 存储安全

```bash
# 设置严格的文件权限
chmod 600 master_key.txt    # 只有所有者可读写
chown app:app master_key.txt # 设置正确的所有者

# 避免在以下位置存储密钥
# ❌ /tmp/master_key         (临时目录)
# ❌ ~/Desktop/master_key    (用户桌面)
# ❌ /var/www/master_key     (Web目录)
# ✅ /etc/cookrpc/master_key (系统配置)
# ✅ ~/.cookrpc/master_key   (用户配置)
```

### 3. 传输安全

```bash
# 安全的密钥传输方式
scp -i ~/.ssh/id_rsa master_key.txt user@server:/etc/cookrpc/

# 使用加密的压缩包
tar czf - master_key.txt | gpg -c | ssh user@server 'cat > master_key.tar.gz.gpg'
```

### 4. 版本控制

```gitignore
# .gitignore - 永远不要提交密钥文件
master_key.txt
config/master_key.txt
*.key
*.pem
.env
config/.env
```

### 5. 密钥轮换

```bash
# 定期轮换密钥（建议每3-6个月）

# 1. 生成新密钥
./generate_master_key -l 32 -o new_master_key.txt

# 2. 逐步替换各服务器上的密钥
for server in server1 server2 server3; do
    scp new_master_key.txt $server:/etc/cookrpc/master_key.new
    ssh $server "sudo mv /etc/cookrpc/master_key.new /etc/cookrpc/master_key"
    ssh $server "sudo systemctl restart cookrpc"
done

# 3. 安全删除旧密钥
shred -vfz -n 3 old_master_key.txt
```

## 🔍 故障排除

### 检查密钥配置

```bash
# 检查环境变量
echo "Environment: $COOKRPC_MASTER_KEY"

# 检查文件是否存在
ls -la config/master_key.txt
ls -la /etc/cookrpc/master_key
ls -la ~/.cookrpc/master_key

# 检查文件权限
stat config/master_key.txt
```

### 验证密钥强度

```bash
# 检查密钥长度
wc -c < master_key.txt

# 检查字符多样性
grep -o . master_key.txt | sort | uniq -c | wc -l
```

### 日志查看

```bash
# 查看CookRPC日志中的密钥加载信息
grep "Master key" /var/log/cookrpc.log

# 可能的日志消息：
# ✅ "Master key loaded from environment variable"
# ✅ "Master key loaded from config/master_key.txt"
# ⚠️  "Using default master key - NOT recommended for production!"
# ❌ "No master key found in any configuration source"
```

## 📚 相关文档

- [CookRPC加密机制详解](ENCRYPTION_DETAILS.md)
- [部署指南](DEPLOYMENT_GUIDE.md)
- [安全配置检查表](SECURITY_CHECKLIST.md)

## ❓ 常见问题

**Q: 主密钥丢失了怎么办？**
A: 主密钥丢失后，之前加密的数据将无法解密。务必做好密钥备份，建议使用多个安全位置存储备份。

**Q: 可以动态更换主密钥吗？**
A: 当前实现不支持动态更换。更换密钥需要重启服务，并且会影响正在传输的数据。

**Q: 为什么不用AES等标准算法？**
A: 当前实现使用自定义算法主要用于教学和演示。生产环境建议使用经过验证的标准加密库如OpenSSL。

**Q: 环境变量中的密钥安全吗？**
A: 相对安全，但要注意进程列表可能暴露环境变量。确保系统访问权限控制得当。 
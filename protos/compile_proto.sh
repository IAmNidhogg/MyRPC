#!/bin/bash

# 使用vcpkg安装的protoc
PROTOC="/root/.vcpkg/installed/x64-linux/tools/protobuf/protoc"

# 检查 protoc 是否可用
if [ ! -x "$PROTOC" ]; then
    echo "vcpkg protoc not found at $PROTOC"
    exit 1
fi

# 获取 protoc 版本
PROTOC_VERSION=$("$PROTOC" --version | cut -d' ' -f2)
echo "Using protoc version: $PROTOC_VERSION"

# 清理之前生成的文件
rm -f *.pb.h *.pb.cc

# 编译 proto 文件
"$PROTOC" \
    --cpp_out=. \
    --proto_path=. \
    --experimental_allow_proto3_optional \
    *.proto

if [ $? -eq 0 ]; then
    echo "Successfully compiled proto files"
else
    echo "Failed to compile proto files"
    exit 1
fi
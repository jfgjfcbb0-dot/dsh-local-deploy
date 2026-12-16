#!/usr/bin/env bash
# 在 MX Linux / Debian 上安装 Node 22（npmmirror 国内源），并启动 DeepSeek Harness
set -e

NODE_VER="v22.19.0"
INSTALL_DIR="/opt/node22"

echo "==> [1/5] 检测架构"
ARCH=$(uname -m)
case "$ARCH" in
  x86_64)  NODE_ARCH="linux-x64" ;;
  aarch64) NODE_ARCH="linux-arm64" ;;
  *) echo "不支持的架构: $ARCH"; exit 1 ;;
esac
echo "    架构: $ARCH -> $NODE_ARCH"

echo "==> [2/5] 从 npmmirror 下载 Node $NODE_VER"
cd /tmp
rm -f node22.tar.xz
wget -q --show-progress \
  "https://npmmirror.com/mirrors/node/${NODE_VER}/node-${NODE_VER}-${NODE_ARCH}.tar.xz" \
  -O node22.tar.xz

echo "==> [3/5] 解压到 $INSTALL_DIR"
sudo rm -rf "$INSTALL_DIR"
sudo mkdir -p "$INSTALL_DIR"
sudo tar -xJf node22.tar.xz -C "$INSTALL_DIR" --strip-components=1

echo "==> [4/5] 把 $INSTALL_DIR/bin 写入 ~/.bashrc 并立即生效"
grep -q "$INSTALL_DIR/bin" ~/.bashrc || \
  echo "export PATH=$INSTALL_DIR/bin:\$PATH" >> ~/.bashrc
export PATH="$INSTALL_DIR/bin:$PATH"

echo "==> 验证版本"
node -v
npm -v

echo "==> [5/5] 启动 DeepSeek Harness (dsh web)"
echo "    首次会用国内 npm 源装包，已自动配置 registry"
npm config set registry https://registry.npmmirror.com --location=user
exec npx -y @deepseek-ai/dsh web

#!/usr/bin/env bash
# ============================================================
# MX Linux 重装后一键配置：Node 22 + dsh + Tailscale + 远程访问
# 用法：bash setup-dsh.sh
# ============================================================
set -e

echo "=========================================="
echo " Step 1/7: 安装 Node.js 22（淘宝镜像）"
echo "=========================================="
NODE_VER="v22.19.0"
INSTALL_DIR="/opt/node22"

if [ -x "$INSTALL_DIR/bin/node" ]; then
    echo "Node 22 已存在，跳过"
else
    cd /tmp
    ARCH=$(uname -m)
    case "$ARCH" in
      x86_64)  NODE_ARCH="linux-x64" ;;
      aarch64) NODE_ARCH="linux-arm64" ;;
      *) echo "不支持的架构: $ARCH"; exit 1 ;;
    esac
    echo "下载 Node $NODE_VER ($NODE_ARCH) ..."
    wget -q --show-progress \
      "https://npmmirror.com/mirrors/node/${NODE_VER}/node-${NODE_VER}-${NODE_ARCH}.tar.xz" \
      -O node22.tar.xz
    sudo rm -rf "$INSTALL_DIR"
    sudo mkdir -p "$INSTALL_DIR"
    sudo tar -xJf node22.tar.xz -C "$INSTALL_DIR" --strip-components=1
    rm -f node22.tar.xz
fi

# PATH 写入 bashrc
grep -q "$INSTALL_DIR/bin" ~/.bashrc || \
  echo "export PATH=$INSTALL_DIR/bin:\$PATH" >> ~/.bashrc
export PATH="$INSTALL_DIR/bin:$PATH"

echo "Node: $(node -v)"
echo "npm:  $(npm -v)"

echo ""
echo "=========================================="
echo " Step 2/7: 配置 npm 国内源 + 安装 pnpm"
echo "=========================================="
npm config set registry https://registry.npmmirror.com --location=user
npm install -g pnpm
echo "pnpm: $(pnpm -v)"

echo ""
echo "=========================================="
echo " Step 3/7: 安装 socat + ufw 防火墙配置"
echo "=========================================="
sudo apt update -qq
sudo apt install -y socat ufw curl wget
# 放行 3081 端口给局域网
sudo ufw allow 3081/tcp 2>/dev/null || true
echo "防火墙已放行 3081"

echo ""
echo "=========================================="
echo " Step 4/7: 安装 Tailscale"
echo "=========================================="
if command -v tailscale >/dev/null 2>&1; then
    echo "Tailscale 已安装，跳过"
else
    curl -fsSL https://tailscale.com/install.sh | sh || {
        echo "[!] Tailscale 官方脚本失败，尝试直接下载 deb"
        cd /tmp
        wget -q https://pkgs.tailscale.com/stable/debian/bookworm/latest_arm64.deb -O tailscale.deb 2>/dev/null || \
        wget -q https://pkgs.tailscale.com/stable/debian/bookworm/latest_amd64.deb -O tailscale.deb
        sudo apt install -y ./tailscale.deb
    }
fi
sudo systemctl enable --now tailscaled
echo ""
echo ">>> 重要：现在需要登录 Tailscale"
echo ">>> 运行: sudo tailscale up"
echo ">>> 它会给你一个 URL，浏览器打开登录"
echo ">>> 登录后运行: tailscale ip -4  拿到 100.x.x.x 地址"
echo ""

echo ""
echo "=========================================="
echo " Step 5/7: 创建 systemd 服务（dsh + socat）"
echo "=========================================="

# 获取当前用户和 home
CURRENT_USER=$(whoami)
HOME_DIR=$(echo ~)

# --- dsh-web.service ---
sudo tee /etc/systemd/system/dsh-web.service > /dev/null <<EOF
[Unit]
Description=DeepSeek Harness Web UI
After=network.target

[Service]
Type=simple
User=$CURRENT_USER
Environment=PATH=/opt/node22/bin:/usr/local/bin:/usr/bin:/bin
WorkingDirectory=$HOME_DIR
# --trusted-host 后面换成你的 Tailscale IP（100.x.x.x:3081）
# 首次启动后再用 sudo systemctl edit dsh-web 修改
ExecStart=/opt/node22/bin/npx -y @deepseek-ai/dsh web --trusted-host 100.x.x.x:3081
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

# --- socat-forward.service ---
sudo tee /etc/systemd/system/socat-forward.service > /dev/null <<EOF
[Unit]
Description=Forward 0.0.0.0:3081 to dsh 127.0.0.1:3080
After=dsh-web.service
Requires=dsh-web.service

[Service]
Type=simple
ExecStart=/usr/bin/socat TCP-LISTEN:3081,fork,reuseaddr TCP:127.0.0.1:3080
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
echo "systemd 服务已创建：dsh-web.service、socat-forward.service"

echo ""
echo "=========================================="
echo " Step 6/7: 首次启动 dsh（让它生成配置）"
echo "=========================================="
echo "先手动跑一次，配置模型和 API Key："
echo ""
echo "  npx -y @deepseek-ai/dsh web --no-open"
echo ""
echo "然后浏览器打开终端打印的 URL，在「设置 → 模型」里："
echo "  - Provider: 自定义/OpenAI 兼容"
echo "  - Base URL: https://api.deepseek.com"
echo "  - API Key: 去 https://platform.deepseek.com 申请"
echo "  - Model: deepseek-chat 或 deepseek-reasoner"
echo ""

echo ""
echo "=========================================="
echo " Step 7/7: 安装插件"
echo "=========================================="
echo "dsh 跑起来后，在 Web UI 的「插件 → 添加插件」里输入："
echo ""
echo "  1. dsh-whale-widget          （小鲸鱼余额挂件）"
echo "  2. dsh-startup-screen       （如果 GitHub 连不上，用浏览器下 zip 后 link: 安装）"
echo ""
echo "命令行方式："
echo "  npx -y @deepseek-ai/dsh plugin --profile web add dsh-whale-widget"
echo ""

echo ""
echo "=========================================="
echo " 全部完成！后续操作："
echo "=========================================="
echo ""
echo "1. 登录 Tailscale："
echo "     sudo tailscale up"
echo "     tailscale ip -4   # 拿到 100.x.x.x"
echo ""
echo "2. 把 Tailscale IP 填进 systemd 服务："
echo "     sudo nano /etc/systemd/system/dsh-web.service"
echo "     把 --trusted-host 100.x.x.x:3081 里的 x 换成实际 IP"
echo "     sudo systemctl daemon-reload"
echo ""
echo "3. 启动开机自启："
echo "     sudo systemctl enable --now dsh-web socat-forward"
echo ""
echo "4. 手机装 Tailscale App，登录同一账号"
echo ""
echo "5. 手机浏览器打开（先手动跑一次 dsh 拿 token）："
echo "     http://100.x.x.x:3081/?token=终端打印的token"
echo ""
echo "6. 局域网内也能用："
echo "     http://192.168.x.x:3081/?token=xxx"
echo ""

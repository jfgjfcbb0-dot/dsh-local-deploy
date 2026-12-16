#!/usr/bin/env bash
# DeepSeek API 首次调用一键脚本（MX Linux / Debian）
# 用法：
#   1. 先去 https://platform.deepseek.com/api_keys 申请一个 API Key
#   2. 把下面这行换成你自己的 key，然后整条脚本粘到终端执行：
#      DEEPSEEK_API_KEY="sk-你的key" bash deepseek-setup.sh
set -e

echo "==> [1/4] 安装 python3-venv / python3-pip（如已装会自动跳过）"
sudo apt update -qq
sudo apt install -y python3-venv python3-pip

WORKDIR="$HOME/deepseek-test"
echo "==> [2/4] 创建工作目录 $WORKDIR 和虚拟环境"
mkdir -p "$WORKDIR"
cd "$WORKDIR"
if [ ! -d ".venv" ]; then
    python3 -m venv .venv
fi

echo "==> [3/4] 用清华镜像安装 openai SDK"
"$WORKDIR/.venv/bin/pip" install -q --upgrade pip
"$WORKDIR/.venv/bin/pip" install -q -i https://pypi.tuna.tsinghua.edu.cn/simple openai

echo "==> [4/4] 写入测试脚本并执行"
cat > "$WORKDIR/test.py" <<'PYEOF'
import os, sys
from openai import OpenAI

key = os.environ.get("DEEPSEEK_API_KEY", "").strip()
if not key or key.startswith("sk-你的"):
    print("[FAIL] 没有检测到有效的 DEEPSEEK_API_KEY")
    print("       请先执行: export DEEPSEEK_API_KEY='sk-真实key'")
    sys.exit(1)

client = OpenAI(api_key=key, base_url="https://api.deepseek.com")
print("--> 正在调用 deepseek-flash ...")
resp = client.chat.completions.create(
    model="deepseek-flash",
    messages=[
        {"role": "system", "content": "你是一个简洁的助手。"},
        {"role": "user",   "content": "用一句话证明你能正常工作，并告诉我你是什么模型。"},
    ],
    stream=False,
)
print("=== DeepSeek 返回 ===")
print(resp.choices[0].message.content)
print("=== 用量 ===")
print(resp.usage)
PYEOF

if [ -z "$DEEPSEEK_API_KEY" ]; then
    echo ""
    echo "[提示] 本次没有传入 DEEPSEEK_API_KEY，环境已就绪。"
    echo "       之后只需两步即可调用："
    echo "         export DEEPSEEK_API_KEY='sk-你的真实key'"
    echo "         $WORKDIR/.venv/bin/python $WORKDIR/test.py"
    exit 0
fi

"$WORKDIR/.venv/bin/python" "$WORKDIR/test.py"

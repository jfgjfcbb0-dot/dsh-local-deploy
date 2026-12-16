# DSH 本地部署 / 修复脚本

在 Debian/Ubuntu 类环境部署 Node 版 DSH 服务、配置 DeepSeek API、修复 Node 运行环境的一组 shell 脚本。

## 脚本

- `setup-dsh.sh`：下载 Node 22、配置 npm 国内镜像、写 systemd / 反向代理单元
- `deepseek-setup.sh`：用 `DEEPSEEK_API_KEY` 环境变量初始化 OpenAI 兼容客户端配置
- `fix-node-and-run-dsh.sh`：修复 Node 环境并拉起 DSH 服务

## 用法

```bash
export DEEPSEEK_API_KEY=你的key
bash setup-dsh.sh
```

## 注意

- 端口、可信主机（`--trusted-host`）、镜像源按实际环境修改；脚本里的 `100.x.x.x` / `192.168.x.x` 均为占位。
- API Key 只从环境变量读取，不要写进脚本或提交入库。

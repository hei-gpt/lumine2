# Lumine 2 部署仓库

**Lumine 2** 是南洋理工大学与上海交通大学联合发布、字节跳动参与的开源通用游戏智能体，
基于 **Qwen3.5-9B**，只看屏幕画面、只用键鼠操作，实时通关现代 3A 游戏主线。

| 项目 | 链接 |
|---|---|
| 项目主页 | https://www.lumine2-ai.org/ |
| 官方仓库 | https://github.com/LumineResearch/Lumine2 |
| 模型权重 | https://huggingface.co/LumineResearch/Lumine2 |
| 技术报告 | https://arxiv.org/abs/2612.02332 |
| 开源数据集 | https://huggingface.co/datasets/LumineResearch/Lumine2-data |

> 本仓库是官方代码的**部署副本**：`server/` `client/` `docs/` 为上游原样内容（Apache-2.0），
> 额外提供权重获取脚本与说明。**模型权重不在本仓库**，原因见 [WEIGHTS.md](WEIGHTS.md)。
>
> 📋 **换新机器部署请看 [DEPLOY.md](DEPLOY.md)** —— 含前置检查、完整部署步骤与排障。
>
> 上游原始说明保留在 [README.upstream.zh-CN.md](README.upstream.zh-CN.md) / [README.upstream.md](README.upstream.md)。

## 核心能力

- **完整通关 3A 主线**：《赛博朋克 2077》23.7 小时、《漫威蜘蛛侠 2》约 23 小时
- **零样本跨游戏泛化**：训练集外的《赛博朋克 2077：往日之影》22.9 小时通关
- **消费级显卡实时**：单张 RTX 5090 D v2 (24 GB) 与游戏同卡共跑，峰值显存 14.1 GB，单步 136 ms
- **SASH 双时间尺度记忆**：128K 上下文内同时保留最近 24 秒画面与 15 轮跨分钟推理情节
- **Adaptive Thinking**：动态决定"直接行动"还是"先思考后行动"

## 仓库结构

```
.
├── server/              官方实时推理引擎（SASH，FP8，OpenAI 兼容 API）
├── client/              官方评测客户端（画面捕获 + 系统级键鼠执行）
├── docs/                上游文档
├── scripts/
│   ├── fetch_weights.sh 权重拉取（official / gguf）
│   └── verify.sha256    权重完整性校验
├── weights.sha256       权重 sha256 清单
├── WEIGHTS.md           权重获取说明 + 两个版本对照
├── DEPLOY.md            新机部署清单 + 排障
└── LICENSE              Apache-2.0
```

## 快速开始

> 完整步骤（含前置检查、交互安装、排障）见 **[DEPLOY.md](DEPLOY.md)**。以下是精简版。

### 1. 前置条件

| 组件 | 要求 |
|---|---|
| 服务端 | Linux x86_64 (Ubuntu 22.04/24.04) 或 WSL2，或原生 Windows x64（免编译）；Python 3.13 |
| 服务端 GPU | RTX 50 系 (SM120) / H100 (SM90) / RTX 40 系 (SM89)；显存 ≥ 16 GB，推荐 24 GB+；Linux/WSL2 需 CUDA 13.0 / 13.3 |
| 客户端 | Windows 10/11（Linux 桌面为实验性）；Python 3.10+ |

### 2. 获取权重

**权重 17.98 GiB 不在 Git 仓库里**，需单独拉取。详见 [WEIGHTS.md](WEIGHTS.md)。

```bash
pip install -U huggingface_hub
hf auth login

# 官方 bf16 权重（可驱动官方客户端）
bash scripts/fetch_weights.sh official E:/models/Lumine2
```

磁盘建议放 E 盘（C 盘仅剩 54 GiB，D 盘仅剩 14 GiB）。

### 3. 启动服务端

```bash
cd server
bash install.sh
MODEL_PATH=/e/models/Lumine2 MAX_LEN=131072 bash start.sh --port 8000
```

### 4. 启动客户端（Windows）

```powershell
cd client
pip install -e .
$env:MODEL_BASE_URL = "http://localhost:8000"
python run.py --game cyberpunk_2077_cn
```

服务端提供 OpenAI 兼容接口，客户端默认连 `http://localhost:8000`。
可用 `--model-api-url` 指向远端推理服务。

### 5. 校验权重

```bash
bash scripts/verify.sha256 E:/models
```

## ⚠️ 关于 GGUF 量化版

社区已有 GGUF 量化版（`AtomicChat/Lumine2-GGUF`，Q4_K_M 仅 5.43 GiB），但**接不进官方客户端**：

客户端对服务端 `/health` 有硬性字段契约（`reasoning` `force_thinking_steps`
`action_window_frames` `max_len` `reasoning_history_rounds`）并强依赖 `POST /reset` 端点，
而 `llama-server` 的 `/health` 无法提供这些字段、也没有 `/reset`，客户端会在启动第一步报错。
官方 SASH 引擎同样只支持 safetensors。

**要复现论文级能力请用官方 bf16 权重；GGUF 仅适合独立推理与量化对比实验。**
详细对比见 [WEIGHTS.md](WEIGHTS.md)。

## 许可

代码与权重均为 **Apache-2.0**。原始作者：LumineResearch（南洋理工大学、上海交通大学、字节跳动）。
本仓库仅作部署副本，请保留上游 `LICENSE` 与 `NOTICE`（若有）。

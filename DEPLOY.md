# 新机部署清单

从零到跑通 Lumine 2 的完整步骤。假设目标机器已装 NVIDIA 驱动。

## 0. 前置确认

| 项 | 要求 | 检查命令 |
|---|---|---|
| GPU | RTX 50 系 (SM120) / H100 (SM90) / RTX 40 系 (SM89) | `nvidia-smi --query-gpu=name,compute_cap --format=csv` |
| 显存 | ≥ 16 GB（推荐 24 GB+） | `nvidia-smi --query-gpu=memory.total --format=csv` |
| 磁盘 | 权重 18 GiB + 环境，建议 ≥ 60 GB 可用 | `df -h` |
| CUDA | Linux/WSL2 需 13.0 / 13.3（原生 Windows 不需装） | `nvcc --version` |
| Python | 服务端 3.13 / 客户端 3.10+ | `python --version` |

> 服务端与游戏同卡运行时，显存需同时容纳游戏与模型（官方实测峰值 14.1 GB）。

## 1. 拉代码

```bash
git clone https://github.com/hei-gpt/lumine2.git
cd lumine2
```

仓库仅约 7 MB，不含权重。

## 2. 拉权重

权重 17.98 GiB，**需单独下载**，权重目录建议放大盘（如 `E:/models`）。

```bash
pip install -U huggingface_hub
hf auth login          # 需 HF 账号 + write token: https://huggingface.co/settings/tokens

bash scripts/fetch_weights.sh official /path/to/models/Lumine2
```

脚本会先校验 HF 登录状态，未登录会立即报错退出（不会卡在交互输入）。

**手动下载备选**：<https://huggingface.co/LumineResearch/Lumine2/tree/main>
需 4 个 `model-*.safetensors` 分片 + `model.safetensors.index.json` + tokenizer + 配置文件，缺任一分片会加载失败。

## 3. 校验权重

```bash
bash scripts/verify.sha256 /path/to/models
```

清单在 `weights.sha256`（sha256 取自 HF LFS oid）。脚本兼容
sha256sum / shasum / openssl / certutil 四种工具，Windows CRLF 清单也能正确解析。

## 4. 装服务端

```bash
cd server
bash install.sh
```

> **注意**：`install.sh` 会**交互式提问**模型目录（`Model directory / Local Lumine 2 checkpoint directory`）。
> 在新机上请把权重路径填在这里。自动化部署可先设 `MODEL_PATH` 环境变量再运行，或直接用管道应答：
>
> ```bash
> printf '/path/to/models/Lumine2\n' | bash install.sh
> ```

## 5. 起服务端

```bash
MODEL_PATH=/path/to/models/Lumine2 MAX_LEN=131072 bash start.sh --port 8000
```

默认值：paged split-KV + FP8 attention + ViT/decode CUDA graphs + reasoning 开启 + 128K 上下文。

常用参数：

| 参数 | 作用 |
|---|---|
| `--reasoning`（默认） | 保留跨分钟思考轮次，走 Adaptive Thinking |
| `--no-reasoning` | 纯动作模式，只保留最近若干帧画面 |
| `--reasoning-history-rounds N` | 保留的思考轮数 |
| `--action-window-frames N` | 动作模式保留的画面帧数 |
| `--reasoning-temperature` / `--reasoning-top-p` | 思考阶段采样参数 |
| `--port` | 监听端口（默认 8000） |

启动前会检查 `MODEL_PATH/config.json` 是否存在，缺失直接退出。

**验证**：

```bash
curl -s http://localhost:8000/health
```

必须返回 JSON 且包含这些字段（客户端会强校验，缺一个就报错）：
`reasoning`(bool) · `force_thinking_steps`(int) · `action_window_frames` · `max_len`
（reasoning 模式下还需 `reasoning_history_rounds`(int)）

## 6. 装客户端（Windows）

```powershell
cd client
powershell -ExecutionPolicy Bypass -File install.ps1
```

脚本用 uv 自动准备 Python 3.13 环境（存于 `client/.venv/`）。

## 7. 连客户端

```powershell
$env:MODEL_BASE_URL = "http://localhost:8000"
python run.py --game cyberpunk_2077_cn
```

可用游戏标识见 `client/config.json`：
`genshin_impact_cn` / `genshin_impact_en` / `cyberpunk_2077_cn` / `cyberpunk_2077_en` /
`spider_man_2_cn` / `spider_man_2_en`

跨机部署时把 `MODEL_BASE_URL` 改为服务端地址（如 `http://192.168.x.x:8000`）。

若连接失败，先在服务端所在环境验证：

```bash
curl -s http://localhost:8000/health    # 服务端本机
```

Windows 访问 WSL2 的 `localhost` 转发若不通，见微软 WSL 网络文档。

## 8. 完整流程检查表

- [ ] `nvidia-smi` 可见 GPU，compute_cap 匹配（8.9 / 9.0 / 12.0）
- [ ] 磁盘剩余 ≥ 60 GB
- [ ] 代码已 clone
- [ ] 权重已下载到大盘
- [ ] `scripts/verify.sha256` 全部通过
- [ ] `install.sh` 交互时填了正确模型目录
- [ ] 服务端启动无报错，`/health` 返回完整字段
- [ ] 客户端 `install.ps1` 执行成功
- [ ] 客户端 `run.py` 能连上并开始采集画面

## 排障

**服务端起不来**
- `No config.json in MODEL_PATH=...` → 模型目录指错，或只下了分片没下 `config.json`
- 显存不足 → 降 `MAX_LEN`（如 32768），或改用 `--no-reasoning`

**客户端启动即报 `/health` 字段缺失**
- 服务端不是官方 SASH 引擎（比如换成了 llama-server）。官方客户端对
  `/health` 有硬性字段契约并依赖 `POST /reset`，**llama-server 无法满足**。
  GGUF 量化权重只能做独立推理，接不进本客户端（详见 [WEIGHTS.md](WEIGHTS.md)）

**画面采集失败**
- 确认游戏以窗口或全屏运行且未被独占；`client/docs/CONFIGURATION.md` 有各平台配置附录

**单步超时（超过 200 ms）**
- 确认 GPU 型号在支持列表；确认与游戏同卡时显存未打满；
  远端部署参考 README 的部署方式对比表

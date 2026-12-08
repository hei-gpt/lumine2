# 权重获取说明

本仓库**不包含模型权重**。Lumine2 权重合计 17.98 GiB，远超 GitHub 单文件 100 MiB 硬限制，
因此权重不入 Git 历史（详见 [WEIGHTS.md](WEIGHTS.md)）。

## 两个版本

| | 官方 bf16 | GGUF Q4_K_M 量化版 |
|---|---|---|
| 来源 | `LumineResearch/Lumine2` | `AtomicChat/Lumine2-GGUF` |
| 体积 | 17.98 GiB | 6.29 GiB（含 mmproj 0.86 GiB） |
| 格式 | safetensors | GGUF |
| 推理引擎 | 官方 SASH 引擎（`server/`） | llama.cpp（`llama-server`） |
| 接官方客户端 | ✅ | ❌ 见下方限制 |
| 精度 | 论文基准全部来自此版 | Q4 量化，约 1%~2% 退化 |

## ⚠️ 关键限制：GGUF 接不进官方客户端

官方客户端 `client/lumine2_client/model/client.py` 的 `check_server_config()` 对服务端 `/health`
有**硬性字段契约**，且强依赖 `POST /reset` 端点：

```
/health 必须返回: reasoning(bool) · force_thinking_steps(int)
                   action_window_frames · max_len
                   reasoning_history_rounds(int, reasoning 模式下必填)
/reset  必须存在: 用于清空 KV cache 与推理历史
```

`llama-server` 的 `/health` 是通用健康检查，无法提供上述字段，也没有 `/reset`。
因此 **GGUF + llama.cpp 只能做独立推理，无法驱动官方客户端玩游戏**。

官方 SASH 引擎同理只支持 safetensors —— `server/sash/engine.py` 自行实现 `load_weights()`，
全仓库对 `gguf` 零引用。

结论：**要完整复现官方能力（通关 3A、Adaptive Thinking、SASH 双时间尺度记忆），必须用官方 bf16 权重。**
GGUF 适合本地轻量推理、离线测试、量化对比实验。

## 获取方式

### 方式一：HF 镜像（推荐）

先登录 HF（需要账号 + write token）：

```bash
hf auth login
```

然后拉取：

```bash
# 官方 bf16（可驱动官方客户端）
hf download LumineResearch/Lumine2 --local-dir E:/models/Lumine2

# GGUF Q4_K_M（llama.cpp 用）
hf download AtomicChat/Lumine2-GGUF \
  Lumine2-Q4_K_M.gguf mmproj-Lumine2.gguf \
  --local-dir E:/models/Lumine2-GGUF
```

或直接用仓库脚本：

```bash
bash scripts/fetch_weights.sh official E:/models/Lumine2
bash scripts/fetch_weights.sh gguf    E:/models/Lumine2-GGUF
```

### 方式二：直接从 HuggingFace 页面下载

若命令行不便，可浏览器访问 HF 仓库页手动下载：

- 官方 bf16：https://huggingface.co/LumineResearch/Lumine2/tree/main
- GGUF Q4_K_M：https://huggingface.co/AtomicChat/Lumine2-GGUF/tree/main

官方 bf16 需下载 4 个 safetensors 分片 + `model.safetensors.index.json` + tokenizer + 配置文件，
缺任一分片会导致加载失败。GGUF 需下载 `Lumine2-Q4_K_M.gguf` 与 `mmproj-Lumine2.gguf` 两个文件
（`mmproj` 是视觉投影器，缺失则模型看不见屏幕）。

## 完整性校验

```bash
bash scripts/verify.sha256 E:/models/Lumine2
bash scripts/verify.sha256 E:/models/Lumine2-GGUF
```

所有 sha256 取自 HuggingFace LFS oid，逐文件记录于 `weights.sha256`。

## 磁盘规划

权重与推理环境请放 E 盘（C 盘仅剩 54 GiB，D 盘仅剩 14 GiB，均偏紧）：

```
E:/models/Lumine2/          17.98 GiB   官方 bf16
E:/models/Lumine2-GGUF/      6.29 GiB   GGUF 量化
```

官方推理引擎要求显存 ≥ 16 GB（推荐 24 GB 及以上），GPU 需 RTX 50 系（SM120）/
H100（SM90）/ RTX 40 系（SM89），Linux/WSL2 需 CUDA 13.0 / 13.3。

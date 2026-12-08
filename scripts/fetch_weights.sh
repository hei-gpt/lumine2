#!/usr/bin/env bash
# Lumine2 权重拉取脚本
#
# 用法:
#   bash scripts/fetch_weights.sh official <目标目录>   # 官方 bf16 safetensors（17.98 GiB）
#   bash scripts/fetch_weights.sh gguf    <目标目录>   # GGUF Q4_K_M 量化版（6.29 GiB）
#
# 环境要求: 需要 huggingface_hub (pip install -U huggingface_hub) 并已 hf auth login

set -euo pipefail

MODE="${1:-}"
DEST="${2:-}"

if [[ -z "$MODE" || -z "$DEST" ]]; then
  echo "用法: bash scripts/fetch_weights.sh {official|gguf|release} <目标目录>" >&2
  exit 2
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

check_hf() {
  command -v hf >/dev/null 2>&1 || {
    echo "[fetch] 缺少 hf 命令: pip install -U huggingface_hub" >&2
    exit 1
  }
  # 预检登录状态，避免 hf download 卡在交互式输入
  if ! hf auth whoami >/dev/null 2>&1; then
    echo "[fetch] HF 未登录。请先执行: hf auth login" >&2
    echo "[fetch] 需要 HF 账号与 write token（https://huggingface.co/settings/tokens）" >&2
    exit 1
  fi
}

official() {
  local dest="$1"
  echo "[fetch] 官方 bf16 safetensors -> $dest"
  echo "[fetch] 体积 17.98 GiB，请确认目标盘剩余空间充足"
  check_hf
  hf download LumineResearch/Lumine2 --local-dir "$dest"
  echo "[fetch] 完成。校验: bash scripts/verify.sha256 '$dest/..'"
}

gguf() {
  local dest="$1"
  echo "[fetch] GGUF Q4_K_M -> $dest"
  echo "[fetch] 体积 6.29 GiB（Q4_K_M 5.43 + mmproj 0.86）"
  check_hf
  hf download AtomicChat/Lumine2-GGUF \
    Lumine2-Q4_K_M.gguf mmproj-Lumine2.gguf \
    --local-dir "$dest"
  echo "[fetch] 完成。注意: GGUF 仅支持 llama.cpp，无法驱动官方客户端（见 WEIGHTS.md）"
}

case "$MODE" in
  official) official "$DEST" ;;
  gguf)    gguf    "$DEST" ;;
  *) echo "未知模式: $MODE（可选 official|gguf）" >&2; exit 2 ;;
esac

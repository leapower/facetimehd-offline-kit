#!/usr/bin/env bash
# 一键把本仓库同步到 GitHub（建公开仓库 + 推送 + 验证）
# 用法:
#   GITHUB_TOKEN=ghp_xxx bash push-to-github.sh [GitHub用户名]
#
# 也可先把 token 写入 ~/.git-credentials 的 github.com 条目，然后不带环境变量运行。
# 前提: 网络能访问 github.com（需翻墙/加速）；本机有 git 与 curl。

set -uo pipefail

log()  { printf '\n[push-gh] %s\n' "$*"; }
warn() { printf '\n[警告] %s\n' "$*" >&2; }
die()  { printf '\n[错误] %s\n' "$*" >&2; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR" || die "无法进入脚本目录"

# ---------- 1. 取 token ----------
TOKEN="${GITHUB_TOKEN:-}"
if [ -z "$TOKEN" ]; then
  TOKEN=$(git credential fill 2>/dev/null <<'EOF' | sed -n 's/^password=//p'
protocol=https
host=github.com

EOF
)
fi
[ -n "$TOKEN" ] || die "未找到 GitHub token。请用 GITHUB_TOKEN=xxx 传入，或配置 ~/.git-credentials。"

# ---------- 2. 确定用户名 ----------
USER_NAME="${1:-}"
if [ -z "$USER_NAME" ]; then
  USER_NAME=$(curl -sS --max-time 20 -H "Authorization: Bearer $TOKEN" \
    -H "Accept: application/vnd.github+json" https://api.github.com/user 2>/dev/null \
    | grep -oE '"login": *"[^"]+"' | head -1 | cut -d'"' -f4)
fi
[ -n "$USER_NAME" ] || die "无法确定 GitHub 用户名，请把用户名作为第一个参数传入。"
log "GitHub 用户: $USER_NAME"

# ---------- 3. 检查 github.com 可达性 ----------
log "检查 github.com 连通性"
if ! curl -sS -o /dev/null --max-time 20 https://github.com 2>/dev/null; then
  warn "github.com 似乎不可达；git push 可能失败。请确认已开启翻墙/加速。"
fi

# ---------- 4. 确定仓库名 ----------
REPO=$(basename "$SCRIPT_DIR")
# 若脚本在仓库子目录里，退回用固定名
[ "$REPO" = "facetimehd-offline-kit" ] || REPO="facetimehd-offline-kit"
log "目标仓库: $USER_NAME/$REPO"

# ---------- 5. 建公开仓库（已存在则跳过）----------
log "创建公开仓库（若已存在则跳过）"
code=$(curl -sS -o /tmp/gh_create.json -w "%{http_code}" --max-time 30 \
  -X POST https://api.github.com/user/repos \
  -H "Authorization: Bearer $TOKEN" \
  -H "Accept: application/vnd.github+json" \
  -H "Content-Type: application/json" \
  -d "{\"name\":\"$REPO\",\"description\":\"MacBookPro12,1 FaceTime HD 摄像头驱动的离线恢复工具包\",\"private\":false}")
case "$code" in
  201) log "仓库创建成功" ;;
  422) warn "仓库可能已存在，继续推送";;
  *) echo "建仓返回 HTTP=$code"; head -c 400 /tmp/gh_create.json; echo; warn "继续尝试推送";;
esac

# ---------- 6. 推送 ----------
log "推送到 GitHub"
# 设置本地仓库的默认分支为 main（GitHub 习惯），保留现有提交
git branch -M main 2>/dev/null || true
PUSH_URL="https://${USER_NAME}:${TOKEN}@github.com/${USER_NAME}/${REPO}.git"
if GIT_TERMINAL_PROMPT=0 git push -q "$PUSH_URL" HEAD:main 2>&1; then
  log "推送成功"
else
  die "推送失败。请检查: (1) github.com 是否可达 (2) token 是否有 repo 权限"
fi

# ---------- 7. 验证 ----------
log "验证仓库公开且文件齐全"
sleep 1
anon=$(curl -sS -o /dev/null -w "%{http_code}" --max-time 20 \
  "https://api.github.com/repos/${USER_NAME}/${REPO}")
echo "匿名访问 API HTTP=$anon"
curl -sS --max-time 20 "https://api.github.com/repos/${USER_NAME}/${REPO}/contents/?ref=main" \
  | grep -oE '"name": *"[^"]+"' | head -10 || true

log "完成。仓库地址: https://github.com/${USER_NAME}/${REPO}"

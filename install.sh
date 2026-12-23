#!/usr/bin/env bash
# 把 sdd / git 交付 skill 安装到项目或全局 agent 目录:
#   默认 (项目级): 安装 9 个 sdd skill 到 <项目>/{.claude/skills, .agents/skills, .pi/skills}
#   --git:         全局安装 2 个 git 交付 skill (ship-pr / release-ops)
#                  到本机已安装的 agent skills 目录 (~/.claude/skills, ~/.codex/skills,
#                  ~/.gemini/config/skills, ~/.pi/agent/skills)
#   --global-sdd:  全局安装 9 个 sdd skill 到指定目录 (例: ./install.sh --global-sdd ~/.pi/agent/skills)
#
# 选项:
#   --link           使用软链接 (默认, 改一处处处生效)
#   --copy           使用拷贝 (要随项目仓库提交时用)
#   --dirs "d1 d2"   项目级安装时覆盖默认目标目录列表
#   --dry-run        只打印将要执行的操作, 不修改文件
#   -h, --help       显示帮助
#
# 用法:
#   ./install.sh [--copy|--link] [--dirs "d1 d2"] [--dry-run] [项目根目录]
#   ./install.sh --git [--copy|--link] [--dry-run]
#   ./install.sh --global-sdd [--copy|--link] [--dry-run] <目标目录> [更多目录...]
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SDD_SKILLS=(sdd draft req create-cr spec implement-cr review-cr auto-cr runbook)
GIT_SKILLS=(ship-pr release-ops)
RETIRED_SKILLS=(sync-main)   # 已并入别的 skill; 安装时清掉指向本仓库的旧软链

ACTION="project"
MODE="link"
DRY_RUN=false
DIRS_SPEC=".claude/skills .agents/skills .pi/skills"
POSITIONAL=()

usage() {
  sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'
}

while (( $# > 0 )); do
  case "$1" in
    --git) ACTION="git"; shift ;;
    --global-sdd) ACTION="global-sdd"; shift ;;
    --copy) MODE="copy"; shift ;;
    --link) MODE="link"; shift ;;
    --dry-run) DRY_RUN=true; shift ;;
    --dirs)
      [[ $# -ge 2 ]] || { echo "Error: --dirs 需要参数" >&2; exit 2; }
      DIRS_SPEC="$2"
      shift 2
      ;;
    -h|--help) usage; exit 0 ;;
    -*)
      echo "Error: 未知选项: $1" >&2
      usage >&2
      exit 2
      ;;
    *) POSITIONAL+=("$1"); shift ;;
  esac
done

install_set() {
  local target_dir="$1"
  local safe_global="$2"
  shift 2
  local skills=("$@")

  if "$DRY_RUN"; then
    for s in "${skills[@]}"; do
      echo "[dry-run] ($MODE) $target_dir/$s -> $HERE/skills/$s"
    done
    return
  fi

  mkdir -p "$target_dir"
  for s in "${RETIRED_SKILLS[@]}"; do
    if [[ "$(readlink "$target_dir/$s" 2>/dev/null)" = "$HERE/skills/$s" ]]; then
      rm "$target_dir/$s"
    fi
  done
  for s in "${skills[@]}"; do
    local src="$HERE/skills/$s"
    local dst="$target_dir/$s"
    if [[ "$safe_global" = "true" && -e "$dst" && ! -L "$dst" ]]; then
      echo "Error: 拒绝覆盖非软链接的真实目录/文件: $dst" >&2
      exit 1
    fi
    if [[ "$MODE" = "copy" ]]; then
      rm -rf "$dst"
      cp -R "$src" "$dst"
    else
      if [[ -e "$dst" && ! -L "$dst" ]]; then
        rm -rf "$dst"
      fi
      ln -sfnT "$src" "$dst"
    fi
  done
  echo "已安装 ($MODE): $target_dir/{${skills[*]// /,}}"
}

case "$ACTION" in
  project)
    ROOT="${POSITIONAL[0]:-$PWD}"
    ROOT="$(cd "$ROOT" && pwd)"
    read -r -a DIRS <<< "$DIRS_SPEC"
    for dir in "${DIRS[@]}"; do
      install_set "$ROOT/$dir" "false" "${SDD_SKILLS[@]}"
    done
    if ! "$DRY_RUN"; then
      echo
      echo "下一步:"
      echo "  1. 初始化文档目录 (只需一次): python3 $HERE/skills/sdd/scripts/sdd.py init --root $ROOT/docs/sdd"
      echo "  2. 在 Claude Code 里试 /sdd, Codex 里 \$sdd, pi 里按其 skill 调用方式."
      if [[ "$MODE" = "link" ]]; then
        echo "  注意: 软链接指向 $HERE, 别的机器 clone 后不会有; 要随仓库走请用 --copy."
      fi
    fi
    ;;

  git)
    CANDIDATES=(
      "$HOME/.claude|$HOME/.claude/skills"
      "$HOME/.codex|$HOME/.codex/skills"
      "$HOME/.gemini/config|$HOME/.gemini/config/skills"
      "$HOME/.pi/agent|$HOME/.pi/agent/skills"
    )
    installed=0
    for entry in "${CANDIDATES[@]}"; do
      parent="${entry%%|*}"
      target="${entry#*|}"
      if [[ -d "$parent" ]]; then
        install_set "$target" "true" "${GIT_SKILLS[@]}"
        installed=$((installed + 1))
      fi
    done
    if (( installed == 0 )); then
      echo "未检测到任何已安装的 agent 目录 (~/.claude, ~/.codex, ~/.gemini/config, ~/.pi/agent)." >&2
      exit 1
    fi
    ;;

  global-sdd)
    if (( ${#POSITIONAL[@]} == 0 )); then
      echo "Error: --global-sdd 至少需要指定一个目标目录 (例: ~/.pi/agent/skills)" >&2
      exit 2
    fi
    for target in "${POSITIONAL[@]}"; do
      install_set "$target" "true" "${SDD_SKILLS[@]}"
    done
    ;;
esac

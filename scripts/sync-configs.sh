#!/usr/bin/env bash
# @brief 从当前宿主机采集最新个人配置与 Python 依赖到 docker-dev-env，并可选重建/推送镜像
#
# 用法：
#   ./scripts/sync-configs.sh                          # 仅采集宿主机最新配置到 dotfiles/ 和 requirements.txt
#   ./scripts/sync-configs.sh --build                  # 采集后自动重新构建 Docker 镜像
#   ./scripts/sync-configs.sh --build --push <镜像名>   # 采集、构建并推送到镜像仓库
#
# 可选环境变量：
#   CLANG_FORMAT_SRC  指定 .clang-format 源文件（默认优先取 ~/.clang-format，其次 ../02_O30i/.clang-format）
#   IMAGE_TAG         指定构建镜像名（默认 embedded-dev:24.04）

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
DOTFILES_DIR="${ROOT_DIR}/dotfiles"

DO_BUILD=false
DO_PUSH=false
IMAGE_TAG="${IMAGE_TAG:-embedded-dev:24.04}"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --build)
            DO_BUILD=true
            shift
            ;;
        --push)
            DO_PUSH=true
            if [[ -n "${2:-}" && "${2:-}" != --* ]]; then
                IMAGE_TAG="$2"
                shift
            fi
            shift
            ;;
        -h|--help)
            sed -n '2,12p' "$0"
            exit 0
            ;;
        *)
            echo "未知参数: $1" >&2
            exit 1
            ;;
    esac
done

copy_if_exists() {
    local src="$1"
    local dst="$2"
    if [[ -f "$src" ]]; then
        mkdir -p "$(dirname "$dst")"
        cp -f "$src" "$dst"
        echo "[已同步] $src -> ${dst#${ROOT_DIR}/}"
    else
        echo "[跳过]   未找到 $src"
    fi
}

echo "=== 1. 采集个人配置文件 ==="

# .clang-format：优先采用环境变量指定路径，其次 ~/.clang-format，再兜底工程内统一风格
if [[ -n "${CLANG_FORMAT_SRC:-}" ]]; then
    copy_if_exists "${CLANG_FORMAT_SRC}" "${DOTFILES_DIR}/.clang-format"
elif [[ -f "${HOME}/.clang-format" ]]; then
    copy_if_exists "${HOME}/.clang-format" "${DOTFILES_DIR}/.clang-format"
elif [[ -f "${ROOT_DIR}/../02_O30i/.clang-format" ]]; then
    copy_if_exists "${ROOT_DIR}/../02_O30i/.clang-format" "${DOTFILES_DIR}/.clang-format"
fi

# 全局 clangd 配置
copy_if_exists "${HOME}/.config/clangd/config.yaml" "${DOTFILES_DIR}/clangd/config.yaml"

# GDB / tmux / 自定义 Shell 配置
copy_if_exists "${HOME}/.gdbinit" "${DOTFILES_DIR}/.gdbinit"
copy_if_exists "${HOME}/.tmux.conf" "${DOTFILES_DIR}/.tmux.conf"
copy_if_exists "${HOME}/.bashrc.custom" "${DOTFILES_DIR}/.bashrc.custom"

echo "=== 2. 导出用户级 Python 依赖 ==="
if command -v pip3 >/dev/null 2>&1; then
    USER_PKGS="$(pip3 list --user --format=freeze 2>/dev/null || true)"
    if [[ -n "${USER_PKGS}" ]]; then
        {
            echo "# 由 scripts/sync-configs.sh 自动导出 ($(date '+%Y-%m-%d %H:%M:%S'))"
            echo "${USER_PKGS}"
        } > "${ROOT_DIR}/requirements.txt"
        echo "[已同步] pip3 list --user -> requirements.txt"
    else
        echo "[跳过]   pip3 list --user 为空，保留现有 requirements.txt"
    fi
fi

echo "=== 3. 检查变更 ==="
if git -C "${ROOT_DIR}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git -C "${ROOT_DIR}" status -s
fi

if [[ "${DO_BUILD}" == true ]]; then
    echo "=== 4. 构建镜像 ${IMAGE_TAG} ==="
    docker build -t "${IMAGE_TAG}" "${ROOT_DIR}"
fi

if [[ "${DO_PUSH}" == true ]]; then
    echo "=== 5. 推送镜像 ${IMAGE_TAG} ==="
    docker push "${IMAGE_TAG}"
fi

echo "完成！"

#!/bin/bash
# clipsync setup — 一键配置 Wayland ↔ X11 剪贴板同步 + Typora Wayland 修复
set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info()  { echo -e "${GREEN}[✓]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
error() { echo -e "${RED}[✗]${NC} $1"; }

echo "═══════════════════════════════════════════"
echo "  clipsync setup"
echo "  Wayland ↔ X11 剪贴板同步"
echo "═══════════════════════════════════════════"
echo

# ─── 1. 检查依赖 ───
DEPS=(xclip wl-copy wl-paste clipnotify xxh128sum)
MISSING=()
for cmd in "${DEPS[@]}"; do
    if ! command -v "$cmd" &>/dev/null; then
        MISSING+=("$cmd")
    fi
done

if [ ${#MISSING[@]} -gt 0 ]; then
    error "缺少依赖: ${MISSING[*]}"
    echo "  请先安装: sudo pacman -S wl-clipboard xclip clipnotify xxhash"
    exit 1
fi
info "依赖检查通过"

# ─── 2. 检查 clipsync 是否已安装 ───
if ! command -v clipsync &>/dev/null; then
    error "clipsync 未安装"
    echo "  请先安装: yay -S clipsync-git"
    exit 1
fi
info "clipsync 已安装: $(clipsync --version 2>/dev/null || echo '已就绪')"

# ─── 3. 启用 clipsync 服务 ───
if systemctl --user is-active clipsync &>/dev/null; then
    info "clipsync 服务已在运行"
else
    systemctl --user enable --now clipsync
    info "clipsync 服务已启用并启动"
fi

# ─── 4. 配置 Typora (可选) ───
TYPORA_FLAGS="${XDG_CONFIG_HOME:-$HOME/.config}/typora-flags.conf"

if command -v typora &>/dev/null; then
    echo
    echo "检测到 Typora。"
    echo "Typora (Electron) 在 XWayland 下剪贴板无法正常工作，"
    echo "需要以原生 Wayland 模式运行。"
    echo

    NEED_UPDATE=false
    if [ -f "$TYPORA_FLAGS" ]; then
        if grep -q "ozone-platform=x11" "$TYPORA_FLAGS"; then
            warn "当前配置为 XWayland 模式 (剪贴板不工作)"
            NEED_UPDATE=true
        elif grep -q "ozone-platform=wayland" "$TYPORA_FLAGS"; then
            info "Typora 已配置为 Wayland 模式"
        else
            NEED_UPDATE=true
        fi
    else
        NEED_UPDATE=true
    fi

    if [ "$NEED_UPDATE" = true ]; then
        read -rp "是否配置 Typora 为 Wayland 模式? [Y/n] " answer
        answer=${answer:-Y}
        if [[ "$answer" =~ ^[Yy]$ ]]; then
            if [ -f "$TYPORA_FLAGS" ]; then
                cp "$TYPORA_FLAGS" "${TYPORA_FLAGS}.bak"
                warn "已备份旧配置: ${TYPORA_FLAGS}.bak"
            fi
            cat > "$TYPORA_FLAGS" << 'EOF'
# Typora Wayland 原生模式 (由 clipsync setup.sh 生成)
# XWayland 下 Chromium 的 X11 剪贴板无法正常提供数据
--ozone-platform=wayland
--enable-wayland-ime
EOF
            info "已写入 $TYPORA_FLAGS"
            warn "请重启 Typora 使配置生效"
        else
            info "跳过 Typora 配置"
        fi
    fi
else
    info "未检测到 Typora，跳过配置"
fi

# ─── 5. 验证 ───
echo
echo "═══════════════════════════════════════════"
echo "  设置完成"
echo "═══════════════════════════════════════════"
echo
echo "  已更动的内容:"
echo "  • systemd: clipsync.service (enabled)"
if [ -f "$TYPORA_FLAGS" ] && grep -q "ozone-platform=wayland" "$TYPORA_FLAGS" 2>/dev/null; then
echo "  • $TYPORA_FLAGS"
fi
echo
echo "  常用命令:"
echo "  • 查看日志: journalctl --user -u clipsync -f"
echo "  • 重启服务: systemctl --user restart clipsync"
echo

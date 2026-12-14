#!/usr/bin/env bash
# =============================================================================
# terminal-beautify —— Catppuccin Mocha 终端美化一键安装脚本
#
# 安装内容:
#   - JetBrains Mono Nerd Font（用户级，无需 root）
#   - Starship 提示符（Catppuccin Powerline 风格）
#   - GNOME Terminal 配色 / 字体（Catppuccin Mocha）
#   - eza（带图标的 ls）及常用别名
#
# 用法:
#   bash install.sh                 # 安装 / 更新（可重复执行）
#   bash install.sh --dry-run       # 只预览，不做修改
#   bash install.sh --skip-colors   # 不改终端配色（非 GNOME Terminal 时使用）
#   bash install.sh --font-dir DIR  # 从本地字体目录安装（离线场景）
#   bash install.sh --starship-bin FILE --eza-bin FILE  # 使用本地二进制
#   bash install.sh --restart-now   # 安装完成后自动重启终端（会关闭所有终端窗口）
#   bash install.sh --uninstall     # 卸载（保留 starship/eza 可执行文件）
#
# 支持: Debian / Ubuntu / Linux Mint + bash + GNOME Terminal
# 所有改动均在用户目录内，不需要 sudo。
# 若本目录包含 vendor/（starship、eza、字体），将优先使用，可完全离线安装。
# =============================================================================
set -Eeuo pipefail

# ----------------------------- 可自定义参数 ---------------------------------
FONT_FAMILY="JetBrainsMono Nerd Font Mono"
FONT_SIZE=11
MIN_STARSHIP="1.22.0"          # 使用 palette 配色需要 >= 1.22

# Catppuccin Mocha
C_BASE="#1e1e2e"
C_TEXT="#cdd6f4"
C_ROSEWATER="#f5e0dc"
C_CRUST="#11111b"
PALETTE_GSET="['#45475a','#f38ba8','#a6e3a1','#f9e2af','#89b4fa','#f5c2e7','#94e2d5','#bac2de','#585b70','#f38ba8','#a6e3a1','#f9e2af','#89b4fa','#f5c2e7','#94e2d5','#a6adc8']"

# 下载镜像（按顺序尝试，国内优先）
UBUNTU_MIRRORS=(
    "https://mirrors.aliyun.com/ubuntu"
    "https://mirrors.tuna.tsinghua.edu.cn/ubuntu"
)
DEBIAN_MIRRORS=(
    "https://mirrors.aliyun.com/debian"
    "https://mirrors.tuna.tsinghua.edu.cn/debian"
)

BACKUP_DIR="$HOME/.config/terminal-beautify"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
VENDOR_DIR=""
if [ -n "$SCRIPT_DIR" ] && [ -d "$SCRIPT_DIR/vendor" ]; then
    VENDOR_DIR="$SCRIPT_DIR/vendor"
fi
MARK_BEGIN="# >>> terminal-beautify >>>"
MARK_END="# <<< terminal-beautify <<<"
# 兼容早期手动安装时使用的块标记
LEGACY_BEGIN="# ===== 终端美化 (Catppuccin Mocha + Starship) ====="
LEGACY_END="# ===== 美化结束 ====="

# ----------------------------- 运行时变量 ------------------------------------
DRY_RUN=false
SKIP_COLORS=false
RESTART_NOW=false
DO_UNINSTALL=false
FONT_DIR=""
STARSHIP_BIN_SRC=""
EZA_BIN_SRC=""
FONT_SRC=""
TB_TMP=""

# ----------------------------- 工具函数 --------------------------------------
info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m  ✓\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m  !\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

have() { command -v "$1" >/dev/null 2>&1; }

cleanup() { if [ -n "$TB_TMP" ]; then rm -rf "$TB_TMP"; fi; }
trap cleanup EXIT

fetch_to() {  # fetch_to URL OUT [MAX_SECONDS]
    local url=$1 out=$2 limit=${3:-0}
    [ -n "$DL" ] || return 1
    if [ "$DL" = curl ]; then
        if [ "$limit" -gt 0 ]; then
            curl -fsSL --retry 2 --connect-timeout 10 --speed-limit 1024 --speed-time 30 \
                --max-time "$limit" -o "$out" "$url"
        else
            curl -fsSL --retry 2 --connect-timeout 10 --speed-limit 1024 --speed-time 30 \
                -o "$out" "$url"
        fi
    else
        if [ "$limit" -gt 0 ]; then
            timeout "$limit" wget -q --tries=2 -O "$out" "$url"
        else
            wget -q --tries=2 -O "$out" "$url"
        fi
    fi
}

fetch_stdout() {  # fetch_stdout URL
    [ -n "$DL" ] || return 1
    if [ "$DL" = curl ]; then
        curl -fsSL --connect-timeout 10 --max-time 30 "$1"
    else
        wget -qO- --timeout=30 "$1"
    fi
}

version_ge() {  # version_ge HAVE MIN
    [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" = "$2" ]
}

starship_ver() { "$1" --version 2>/dev/null | awk 'NR==1 {print $2}'; }

usage() {
    cat <<'USAGE'
Catppuccin Mocha 终端美化安装脚本

用法: bash install.sh [选项]

选项:
  -n, --dry-run          只预览将要执行的改动，不做任何修改
      --skip-colors      不修改 GNOME Terminal 的配色和字体
      --font-dir DIR     从本地目录安装 Nerd Font（离线场景）
      --starship-bin FILE 使用本地 starship 二进制（离线迁移）
      --eza-bin FILE     使用本地 eza 二进制（离线迁移）
      --restart-now      安装完成后自动重启终端（会关闭所有终端窗口！）
      --uninstall        卸载美化配置（保留 starship / eza 可执行文件）
  -h, --help             显示本帮助

说明: 本目录若包含 vendor/（starship、eza、字体），会优先使用，可完全离线安装。
USAGE
}

# ----------------------------- 字体 ------------------------------------------
fonts_installed() {
    have fc-list || return 1
    fc-list 2>/dev/null | grep -i 'JetBrainsMono Nerd Font Mono' >/dev/null
}

download_fonts() {  # 输出字体所在目录
    local d="$TB_TMP/fonts"
    mkdir -p "$d"

    # 1) Gitee 镜像（国内速度较好）
    if have git; then
        info "尝试从 Gitee 镜像获取 Nerd Font ..."
        local clone_dir="$d/nf"
        if timeout 240 git clone -q --depth 1 --filter=blob:none --sparse \
                https://gitee.com/mirrors/nerd-fonts.git "$clone_dir" 2>/dev/null; then
            if ( cd "$clone_dir" && timeout 240 git sparse-checkout set \
                    patched-fonts/JetBrainsMono/Ligatures >/dev/null 2>&1 ); then
                if [ -f "$clone_dir/patched-fonts/JetBrainsMono/Ligatures/JetBrainsMonoNerdFont-Regular.ttf" ]; then
                    FONT_SRC="$clone_dir/patched-fonts/JetBrainsMono/Ligatures"
                    return 0
                fi
            fi
        fi
        rm -rf "$clone_dir"
    fi

    # 2) GitHub raw 单文件
    info "尝试从 GitHub raw 下载字体文件 ..."
    local raw="$d/raw" w fam ok_raw=true p
    mkdir -p "$raw"
    for w in Regular Bold Italic BoldItalic; do
        for fam in JetBrainsMonoNerdFont JetBrainsMonoNerdFontMono; do
            p="$raw/$fam-$w.ttf"
            if ! fetch_to \
                "https://raw.githubusercontent.com/ryanoasis/nerd-fonts/master/patched-fonts/JetBrainsMono/Ligatures/$fam-$w.ttf" \
                "$p" 180 2>/dev/null; then
                ok_raw=false
                break 2
            fi
        done
    done
    if $ok_raw && [ -f "$raw/JetBrainsMonoNerdFont-Regular.ttf" ]; then
        FONT_SRC="$raw"
        return 0
    fi
    rm -rf "$raw"

    # 3) GitHub Releases 完整字体包（较大）
    if have unzip; then
        warn "尝试下载完整字体包（约 125MB，可能较慢）..."
        if fetch_to \
                "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip" \
                "$d/JetBrainsMono.zip" 900 2>/dev/null \
           && unzip -q -o "$d/JetBrainsMono.zip" -d "$d/zip" >/dev/null 2>&1 \
           && [ -f "$d/zip/JetBrainsMonoNerdFont-Regular.ttf" ]; then
            FONT_SRC="$d/zip"
            return 0
        fi
    fi

    return 1
}

install_fonts() {
    if fonts_installed; then
        ok "字体已安装，跳过"
        return 0
    fi

    info "安装 JetBrains Mono Nerd Font ..."
    if $DRY_RUN; then
        printf '  [dry-run] 将把字体安装到 ~/.local/share/fonts/JetBrainsMonoNF\n'
        return 0
    fi

    local src=""
    if [ -n "$FONT_DIR" ]; then
        [ -d "$FONT_DIR" ] || die "--font-dir 指定的目录不存在: $FONT_DIR"
        src="$FONT_DIR"
        info "使用本地字体目录: $src"
    else
        if [ -n "$VENDOR_DIR" ] && [ -d "$VENDOR_DIR/fonts" ] \
           && [ -f "$VENDOR_DIR/fonts/JetBrainsMonoNerdFont-Regular.ttf" ]; then
            src="$VENDOR_DIR/fonts"
            info "使用安装包自带字体: $src"
        else
            FONT_SRC=""
            download_fonts || die "字体下载失败。
请手动下载 Nerd Font 后重试：
  https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
解压任意位置后执行：
  bash install.sh --font-dir <解压目录>"
            src="$FONT_SRC"
        fi
    fi
    [ -n "$src" ] && [ -d "$src" ] || die "字体来源目录无效: $src"

    local dest="$HOME/.local/share/fonts/JetBrainsMonoNF"
    install -d "$dest"

    local f p copied=0
    for f in \
        JetBrainsMonoNerdFont-Regular.ttf JetBrainsMonoNerdFont-Bold.ttf \
        JetBrainsMonoNerdFont-Italic.ttf JetBrainsMonoNerdFont-BoldItalic.ttf \
        JetBrainsMonoNerdFontMono-Regular.ttf JetBrainsMonoNerdFontMono-Bold.ttf \
        JetBrainsMonoNerdFontMono-Italic.ttf JetBrainsMonoNerdFontMono-BoldItalic.ttf; do
        p=$(find "$src" -maxdepth 3 -type f -name "$f" -print -quit 2>/dev/null || true)
        if [ -n "$p" ]; then
            if cp -f "$p" "$dest/"; then copied=$((copied + 1)); fi
        fi
    done

    [ "$copied" -gt 0 ] || die "未在 $src 中找到 JetBrainsMonoNerdFont 字体文件"
    fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || fc-cache -f >/dev/null 2>&1 || true

    if ! fonts_installed; then
        die "字体已复制但仍未被 fontconfig 识别，请执行 fc-cache -f 后重试"
    fi
    ok "字体安装完成（$copied 个文件）"
}

# ----------------------------- deb 安装通用逻辑 --------------------------------
pool_urls() {  # pool_urls PACKAGE
    local pkg=$1 letter=${1:0:1} m
    for m in "${UBUNTU_MIRRORS[@]}"; do echo "$m/pool/universe/$letter/$pkg/"; done
    for m in "${DEBIAN_MIRRORS[@]}"; do echo "$m/pool/main/$letter/$pkg/"; done
}

install_from_deb_pools() {  # install_from_deb_pools PACKAGE BIN DEST
    local pkg=$1 bin=$2 dest=$3
    [ -n "$DEB_ARCH" ] || return 1
    have dpkg-deb || return 1

    local work="$TB_TMP/deb-$pkg" url listing cands cand
    mkdir -p "$work"

    for url in $(pool_urls "$pkg"); do
        listing=$(fetch_stdout "$url" 2>/dev/null) || continue
        cands=$(printf '%s\n' "$listing" \
            | grep -oE "${pkg}_[0-9][^\"'<> ]*_${DEB_ARCH}\.deb" \
            | sort -uVr || true)
        [ -n "$cands" ] || continue
        for cand in $cands; do
            fetch_to "$url$cand" "$work/$cand" || continue
            rm -rf "$work/x"; mkdir -p "$work/x"
            dpkg-deb -x "$work/$cand" "$work/x" 2>/dev/null || continue
            [ -x "$work/x/usr/bin/$bin" ] || continue
            # 先在解压目录试运行，避免把缺库的二进制安装到 PATH 里
            if "$work/x/usr/bin/$bin" --version >/dev/null 2>&1; then
                install -m 755 "$work/x/usr/bin/$bin" "$dest"
                return 0
            fi
        done
    done
    return 1
}

# ----------------------------- Starship --------------------------------------
install_starship() {
    local dest="$HOME/.local/bin/starship" found=""

    # 0) 使用本地提供的二进制（离线迁移场景）
    if [ -n "$STARSHIP_BIN_SRC" ]; then
        [ -f "$STARSHIP_BIN_SRC" ] || die "--starship-bin 文件不存在: $STARSHIP_BIN_SRC"
        if $DRY_RUN; then
            printf '  [dry-run] 将把 %s 安装到 %s\n' "$STARSHIP_BIN_SRC" "$dest"
            return 0
        fi
        install -d "$HOME/.local/bin"
        install -m 755 "$STARSHIP_BIN_SRC" "$dest"
        if ! version_ge "$(starship_ver "$dest")" "$MIN_STARSHIP"; then
            rm -f "$dest"
            die "本地 starship 无法运行或版本低于 $MIN_STARSHIP"
        fi
        ok "已使用本地 starship $(starship_ver "$dest")"
        return 0
    fi

    if found=$(command -v starship 2>/dev/null) && version_ge "$(starship_ver "$found")" "$MIN_STARSHIP"; then
        ok "使用已安装的 starship $(starship_ver "$found")"
        return 0
    fi
    if [ -x "$dest" ] && version_ge "$(starship_ver "$dest")" "$MIN_STARSHIP"; then
        ok "starship 已安装（$(starship_ver "$dest")）"
        return 0
    fi

    # 1) 安装包自带二进制（离线优先）
    if [ -n "$VENDOR_DIR" ] && [ -f "$VENDOR_DIR/starship" ]; then
        if $DRY_RUN; then
            printf '  [dry-run] 将使用安装包自带的 starship\n'
            return 0
        fi
        info "使用安装包自带的 starship ..."
        install -d "$HOME/.local/bin"
        install -m 755 "$VENDOR_DIR/starship" "$dest"
        if version_ge "$(starship_ver "$dest")" "$MIN_STARSHIP"; then
            ok "已使用自带 starship $(starship_ver "$dest")"
            return 0
        fi
        rm -f "$dest"
        warn "自带 starship 无法运行（可能架构不匹配），尝试下载 ..."
    fi

    info "安装 starship（需要 >= $MIN_STARSHIP）..."
    if $DRY_RUN; then
        printf '  [dry-run] 将从镜像/GitHub 安装 starship 到 ~/.local/bin\n'
        return 0
    fi

    install -d "$HOME/.local/bin"

    # 2) Ubuntu / Debian 软件源（阿里云/清华镜像）
    if install_from_deb_pools starship starship "$dest" \
       && version_ge "$(starship_ver "$dest")" "$MIN_STARSHIP"; then
        ok "starship $(starship_ver "$dest") 安装完成（deb）"
        return 0
    fi

    # 3) GitHub Releases
    local asset=""
    case "$ARCH" in
        x86_64)  asset="starship-x86_64-unknown-linux-gnu.tar.gz" ;;
        aarch64) asset="starship-aarch64-unknown-linux-gnu.tar.gz" ;;
    esac
    if [ -n "$asset" ]; then
        info "尝试从 GitHub Releases 下载 starship ..."
        local d="$TB_TMP/starship"
        mkdir -p "$d"
        if fetch_to \
                "https://github.com/starship/starship/releases/latest/download/$asset" \
                "$d/starship.tar.gz" 600 2>/dev/null \
           && tar -xzf "$d/starship.tar.gz" -C "$d" starship 2>/dev/null; then
            install -m 755 "$d/starship" "$dest"
            if version_ge "$(starship_ver "$dest")" "$MIN_STARSHIP"; then
                ok "starship $(starship_ver "$dest") 安装完成"
                return 0
            fi
        fi
    fi

    die "starship 安装失败。请手动安装 >= $MIN_STARSHIP 的版本：
  https://starship.rs/guide/#%F0%9F%9A%80-installation
安装后重新运行本脚本。"
}

# ----------------------------- eza -------------------------------------------
install_eza() {
    local dest="$HOME/.local/bin/eza" bin="" found=""

    # 0) 使用本地提供的二进制（离线迁移场景）
    if [ -n "$EZA_BIN_SRC" ]; then
        [ -f "$EZA_BIN_SRC" ] || die "--eza-bin 文件不存在: $EZA_BIN_SRC"
        if $DRY_RUN; then
            printf '  [dry-run] 将把 %s 安装到 %s\n' "$EZA_BIN_SRC" "$dest"
            return 0
        fi
        install -d "$HOME/.local/bin"
        install -m 755 "$EZA_BIN_SRC" "$dest"
        if ! "$dest" --version >/dev/null 2>&1; then
            rm -f "$dest"
            die "本地 eza 无法运行（架构不匹配或缺少依赖）"
        fi
        ok "已使用本地 eza（$("$dest" --version 2>/dev/null | head -n1)）"
        return 0
    fi

    if [ -x "$dest" ] && "$dest" --version >/dev/null 2>&1; then
        bin="$dest"
    elif found=$(command -v eza 2>/dev/null) && "$found" --version >/dev/null 2>&1; then
        bin="$found"
    fi
    if [ -n "$bin" ]; then
        ok "eza 已安装（$("$bin" --version 2>/dev/null | head -n1)）"
        return 0
    fi

    # 1) 安装包自带二进制（离线优先）
    if [ -n "$VENDOR_DIR" ] && [ -f "$VENDOR_DIR/eza" ]; then
        if $DRY_RUN; then
            printf '  [dry-run] 将使用安装包自带的 eza\n'
            return 0
        fi
        info "使用安装包自带的 eza ..."
        install -d "$HOME/.local/bin"
        install -m 755 "$VENDOR_DIR/eza" "$dest"
        if "$dest" --version >/dev/null 2>&1; then
            ok "已使用自带 eza（$("$dest" --version 2>/dev/null | head -n1)）"
            return 0
        fi
        rm -f "$dest"
        warn "自带 eza 无法运行（可能架构不匹配），尝试下载 ..."
    fi

    info "安装 eza ..."
    if $DRY_RUN; then
        printf '  [dry-run] 将安装 eza 到 ~/.local/bin\n'
        return 0
    fi

    install -d "$HOME/.local/bin"

    # 旧版本 / 缺库的二进制会遮挡后续安装，先清掉
    if [ -e "$dest" ]; then rm -f "$dest"; fi

    # 2) GitHub Releases（静态自包含）
    local asset=""
    case "$ARCH" in
        x86_64)  asset="eza_x86_64-unknown-linux-gnu.tar.gz" ;;
        aarch64) asset="eza_aarch64-unknown-linux-gnu.tar.gz" ;;
    esac
    if [ -n "$asset" ]; then
        info "尝试从 GitHub Releases 下载 eza ..."
        local d="$TB_TMP/eza"
        mkdir -p "$d"
        if fetch_to \
                "https://github.com/eza-community/eza/releases/latest/download/$asset" \
                "$d/eza.tar.gz" 240 2>/dev/null \
           && tar -xzf "$d/eza.tar.gz" -C "$d" 2>/dev/null \
           && [ -f "$d/eza" ] \
           && chmod +x "$d/eza" \
           && "$d/eza" --version >/dev/null 2>&1; then
            install -m 755 "$d/eza" "$dest"
            ok "eza 安装完成（$("$dest" --version 2>/dev/null | head -n1)）"
            return 0
        fi
    fi

    # 3) 通过 apt 下载 deb（无需 sudo；需要系统有 libgit2）
    if have apt-get && have dpkg-deb; then
        local d="$TB_TMP/eza-deb"
        mkdir -p "$d"
        if ( cd "$d" && timeout 120 apt-get download eza >/dev/null 2>&1 ); then
            local deb
            deb=$(ls "$d"/eza_*.deb 2>/dev/null | head -n1 || true)
            if [ -n "$deb" ]; then
                mkdir -p "$d/x"
                dpkg-deb -x "$deb" "$d/x" 2>/dev/null || true
                if [ -x "$d/x/usr/bin/eza" ] && "$d/x/usr/bin/eza" --version >/dev/null 2>&1; then
                    install -m 755 "$d/x/usr/bin/eza" "$dest"
                    ok "eza 安装完成（deb）"
                    return 0
                fi
            fi
        fi
    fi

    # 4) Ubuntu / Debian 软件源
    if install_from_deb_pools eza eza "$dest"; then
        ok "eza 安装完成（deb）"
        return 0
    fi

    if [ -e "$dest" ] && ! "$dest" --version >/dev/null 2>&1; then rm -f "$dest"; fi
    warn "eza 安装失败，将保留系统 ls（其他美化不受影响）"
    return 0
}

# ----------------------------- starship 配置 -----------------------------------
write_starship_config() {
    local cfg="$HOME/.config/starship.toml"
    info "写入 Starship 配置 ..."
    if $DRY_RUN; then
        printf '  [dry-run] 将写入 %s\n' "$cfg"
        return 0
    fi

    mkdir -p "$HOME/.config" "$BACKUP_DIR/backups"
    if [ -f "$cfg" ]; then
        cp -f "$cfg" "$BACKUP_DIR/backups/starship.toml.$(date +%Y%m%d-%H%M%S)"
    fi

    cat > "$cfg" <<'STARSHIP_CONF'
"$schema" = 'https://starship.rs/config-schema.json'

format = """
[](fg:red)\
$os\
$username\
[](bg:peach fg:red)\
$directory\
[](bg:yellow fg:peach)\
$git_branch\
$git_status\
$c\
$rust\
$golang\
$nodejs\
$bun\
$php\
$java\
$kotlin\
$haskell\
$python\
$conda\
[](fg:yellow bg:lavender)\
$time\
$cmd_duration\
[](fg:lavender)\
$line_break\
$character"""

palette = 'catppuccin_mocha'

[os]
disabled = false
style = "bg:red fg:crust"

[os.symbols]
Windows = " "
Ubuntu = "󰕈 "
SUSE = " "
Raspbian = "󰐿 "
Mint = "󰣭 "
Macos = "󰀵 "
Manjaro = " "
Linux = "󰌽 "
Gentoo = "󰣨 "
Fedora = "󰣛 "
Alpine = " "
Amazon = " "
Android = " "
Arch = "󰣇 "
Artix = "󰣇 "
CachyOS = " "
CentOS = " "
Debian = "󰣚 "
Redhat = "󱄛 "
RedHatEnterprise = "󱄛 "
Void = " "

[username]
show_always = true
style_user = "bg:red fg:crust"
style_root = "bg:red fg:crust"
format = '[$user]($style)'

[directory]
style = "bg:peach fg:crust"
format = "[ $path ]($style)"
truncation_length = 3
truncation_symbol = "…/"

[directory.substitutions]
"Documents" = "󰈙 "
"Downloads" = " "
"Music" = "󰝚 "
"Pictures" = " "
"Developer" = "󰲋 "

[git_branch]
symbol = ""
style = "bg:yellow"
format = '[[ $symbol $branch ](fg:crust bg:yellow)]($style)'

[git_status]
style = "bg:yellow"
format = '[[($all_status$ahead_behind )](fg:crust bg:yellow)]($style)'

[nodejs]
symbol = ""
style = "bg:yellow"
format = '[[ $symbol( $version) ](fg:crust bg:yellow)]($style)'

[bun]
symbol = ""
style = "bg:yellow"
format = '[[ $symbol( $version) ](fg:crust bg:yellow)]($style)'

[c]
symbol = " "
style = "bg:yellow"
format = '[[ $symbol( $version) ](fg:crust bg:yellow)]($style)'

[rust]
symbol = ""
style = "bg:yellow"
format = '[[ $symbol( $version) ](fg:crust bg:yellow)]($style)'

[golang]
symbol = ""
style = "bg:yellow"
format = '[[ $symbol( $version) ](fg:crust bg:yellow)]($style)'

[php]
symbol = ""
style = "bg:yellow"
format = '[[ $symbol( $version) ](fg:crust bg:yellow)]($style)'

[java]
symbol = " "
style = "bg:yellow"
format = '[[ $symbol( $version) ](fg:crust bg:yellow)]($style)'

[kotlin]
symbol = ""
style = "bg:yellow"
format = '[[ $symbol( $version) ](fg:crust bg:yellow)]($style)'

[haskell]
symbol = ""
style = "bg:yellow"
format = '[[ $symbol( $version) ](fg:crust bg:yellow)]($style)'

[python]
symbol = ""
style = "bg:yellow"
format = '[[ $symbol( $version)(\(#$virtualenv\)) ](fg:crust bg:yellow)]($style)'


[conda]
symbol = "  "
style = "fg:crust bg:yellow"
format = '[$symbol$environment ]($style)'
ignore_base = false

[time]
disabled = false
time_format = "%R"
style = "bg:lavender"
format = '[[  $time ](fg:crust bg:lavender)]($style)'

[line_break]
disabled = true

[character]
disabled = false
success_symbol = '[❯](bold fg:green)'
error_symbol = '[❯](bold fg:red)'
vimcmd_symbol = '[❮](bold fg:green)'
vimcmd_replace_one_symbol = '[❮](bold fg:lavender)'
vimcmd_replace_symbol = '[❮](bold fg:lavender)'
vimcmd_visual_symbol = '[❮](bold fg:yellow)'

[cmd_duration]
show_milliseconds = true
format = " in $duration "
style = "bg:lavender"
disabled = false
show_notifications = true
min_time_to_notify = 45000

[palettes.catppuccin_mocha]
rosewater = "#f5e0dc"
flamingo = "#f2cdcd"
pink = "#f5c2e7"
mauve = "#cba6f7"
red = "#f38ba8"
maroon = "#eba0ac"
peach = "#fab387"
yellow = "#f9e2af"
green = "#a6e3a1"
teal = "#94e2d5"
sky = "#89dceb"
sapphire = "#74c7ec"
blue = "#89b4fa"
lavender = "#b4befe"
text = "#cdd6f4"
subtext1 = "#bac2de"
subtext0 = "#a6adc8"
overlay2 = "#9399b2"
overlay1 = "#7f849c"
overlay0 = "#6c7086"
surface2 = "#585b70"
surface1 = "#45475a"
surface0 = "#313244"
base = "#1e1e2e"
mantle = "#181825"
crust = "#11111b"
STARSHIP_CONF

    local bin="$HOME/.local/bin/starship"
    [ -x "$bin" ] || bin=$(command -v starship 2>/dev/null || true)
    if [ -n "$bin" ] && [ -x "$bin" ]; then
        if ! STARSHIP_CONFIG="$cfg" STARSHIP_LOG=warn "$bin" prompt --status 0 >/dev/null 2>"$TB_TMP/starship.err"; then
            warn "Starship 配置自检失败，请检查 $cfg"
        elif [ -s "$TB_TMP/starship.err" ]; then
            warn "Starship 配置有以下提示："
            sed -n '1,5p' "$TB_TMP/starship.err" >&2
        fi
    fi
    ok "Starship 配置已写入"
}

# ----------------------------- .bashrc ---------------------------------------
BASHRC_BLOCK=$(cat <<'BASHRC_EOF'
# >>> terminal-beautify >>>
# 用户级程序目录（starship / eza）
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) export PATH="$HOME/.local/bin:$PATH" ;;
esac

# 历史记录
HISTSIZE=10000
HISTFILESIZE=20000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend checkwinsize

# eza：带图标的 ls
if command -v eza >/dev/null 2>&1; then
    alias ls='eza --icons=always --group-directories-first'
    alias ll='eza -alF --icons=always --group-directories-first --git'
    alias la='eza -a --icons=always --group-directories-first'
    alias lt='eza --tree --level=2 --icons=always --group-directories-first'
fi

# 常用别名
alias df='df -h'
alias free='free -h'
alias cp='cp -i'
alias mv='mv -i'

# Starship 提示符
if command -v starship >/dev/null 2>&1; then
    eval "$(starship init bash)"
fi
# <<< terminal-beautify <<<
BASHRC_EOF
)

strip_block_awk() {  # stdin -> stdout，去掉标记块（含旧版标记）
    awk -v b="$MARK_BEGIN" -v e="$MARK_END" \
        -v lb="$LEGACY_BEGIN" -v le="$LEGACY_END" '
        $0 == b || $0 == lb { skip = 1; next }
        $0 == e || $0 == le { skip = 0; next }
        !skip               { print }
    '
}

trim_blank_lines() {  # stdin -> stdout，去掉末尾空行
    awk '
        { line[NR] = $0; if ($0 ~ /[^[:space:]]/) last = NR }
        END { for (i = 1; i <= last; i++) print line[i] }
    '
}

apply_bashrc() {
    local rc="$HOME/.bashrc"
    info "配置 ~/.bashrc ..."
    if $DRY_RUN; then
        printf '  [dry-run] 将写入/更新 ~/.bashrc 中的 terminal-beautify 配置块\n'
        return 0
    fi

    [ -f "$rc" ] || { warn "未找到 ~/.bashrc，将创建"; : > "$rc"; }
    mkdir -p "$BACKUP_DIR/backups"
    cp -f "$rc" "$BACKUP_DIR/backups/bashrc.$(date +%Y%m%d-%H%M%S)"

    local tmp
    tmp=$(mktemp)
    strip_block_awk < "$rc" | trim_blank_lines > "$tmp"
    {
        if [ -s "$tmp" ]; then
            cat "$tmp"
            printf '\n'
        fi
        printf '%s\n' "$BASHRC_BLOCK"
    } > "$rc.tb-new"
    cat "$rc.tb-new" > "$rc"
    rm -f "$tmp" "$rc.tb-new"
    ok ".bashrc 配置完成（原文件已备份）"
}

# ----------------------------- GNOME Terminal --------------------------------
apply_terminal() {
    if $SKIP_COLORS; then
        warn "已按参数跳过终端配色"
        return 0
    fi
    if ! have gsettings; then
        warn "未找到 gsettings，跳过终端配色（提示符与字体不受影响）"
        return 0
    fi
    if ! gsettings get org.gnome.Terminal.ProfilesList default >/dev/null 2>&1; then
        warn "未检测到 GNOME Terminal，跳过配色。其他终端请参考 README 手动配置。"
        return 0
    fi

    local uuid base
    uuid=$(gsettings get org.gnome.Terminal.ProfilesList default 2>/dev/null | tr -d "'" || true)

    if [ -z "$uuid" ]; then
        if $DRY_RUN; then
            printf '  [dry-run] 检测到没有默认终端 profile，将创建名为 Catppuccin Mocha 的 profile\n'
            return 0
        fi
        info "创建新的终端 profile ..."
        uuid=$(cat /proc/sys/kernel/random/uuid)
        gsettings set org.gnome.Terminal.ProfilesList list "['$uuid']"
        gsettings set org.gnome.Terminal.ProfilesList default "'$uuid'"
        base="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:$uuid/"
        gsettings set "$base" visible-name 'Catppuccin Mocha' || true
    fi

    base="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:$uuid/"
    if ! gsettings list-keys "$base" >/dev/null 2>&1; then
        warn "无法读取终端 profile 设置，跳过配色"
        return 0
    fi

    local keys="use-theme-colors background-color foreground-color bold-color cursor-colors-set cursor-background-color cursor-foreground-color palette scrollback-unlimited font use-system-font"

    # 首次安装时保存原始设置，供 --uninstall 恢复
    if ! $DRY_RUN; then
        local orig="$BACKUP_DIR/original" k
        mkdir -p "$orig"
        if [ ! -f "$orig/profile-uuid" ]; then
            printf '%s\n' "$uuid" > "$orig/profile-uuid"
            for k in $keys; do
                if gsettings list-keys "$base" 2>/dev/null | grep -xF "$k" >/dev/null; then
                    gsettings get "$base" "$k" > "$orig/key-$k" 2>/dev/null || true
                fi
            done
        fi
    fi

    local failed=0
    gset() {
        local key=$1 val=$2
        if ! gsettings list-keys "$base" 2>/dev/null | grep -xF "$key" >/dev/null; then
            return 0
        fi
        if $DRY_RUN; then
            printf '  [dry-run] gsettings set %s %s %s\n' "$base" "$key" "$val"
        elif ! gsettings set "$base" "$key" "$val" 2>/dev/null; then
            warn "设置 $key 失败"
            failed=1
        fi
    }

    gset use-theme-colors false
    gset background-color "$C_BASE"
    gset foreground-color "$C_TEXT"
    gset bold-color "$C_TEXT"
    gset cursor-colors-set true
    gset cursor-background-color "$C_ROSEWATER"
    gset cursor-foreground-color "$C_BASE"
    gset palette "$PALETTE_GSET"
    gset scrollback-unlimited true
    gset font "$FONT_FAMILY $FONT_SIZE"
    gset use-system-font false

    if [ "$failed" -eq 0 ]; then
        if $DRY_RUN; then
            ok "终端配色与字体会被应用（profile: $uuid）"
        else
            ok "终端配色与字体已应用（profile: $uuid）"
        fi
    else
        warn "部分终端设置未能应用，请检查 gsettings"
    fi
}

# ----------------------------- 重启终端辅助脚本 --------------------------------
write_restart_helper() {
    local helper="$HOME/.local/bin/restart-terminal"
    if $DRY_RUN; then
        printf '  [dry-run] 将创建 %s\n' "$helper"
        return 0
    fi
    install -d "$HOME/.local/bin"
    cat > "$helper" <<'HELPER_EOF'
#!/usr/bin/env bash
# terminal-beautify helper: 重启 GNOME Terminal 服务以加载新字体
# 注意：会关闭所有终端窗口（包括其他标签页里正在运行的任务）
echo -e "\n\033[1;33m⚠ 此操作会关闭所有终端窗口（包括其他标签页中的任务）。\033[0m"
echo "5 秒后自动重启终端，按 Ctrl+C 取消..."
sleep 5
setsid bash -c 'pkill -f "[g]nome-terminal-server"; sleep 1; exec gnome-terminal --window' >/dev/null 2>&1 &
echo "正在重启终端..."
HELPER_EOF
    chmod +x "$helper"
    ok "已创建重启终端脚本: $helper"
}

# ----------------------------- 卸载 ------------------------------------------
do_uninstall() {
    info "开始卸载终端美化配置 ..."

    # 1) .bashrc 标记块
    local rc="$HOME/.bashrc"
    if [ -f "$rc" ] && { grep -qF "$MARK_BEGIN" "$rc" || grep -qF "$LEGACY_BEGIN" "$rc"; }; then
        if $DRY_RUN; then
            printf '  [dry-run] 将从 ~/.bashrc 移除配置块\n'
        else
            local tmp; tmp=$(mktemp)
            strip_block_awk < "$rc" | trim_blank_lines > "$tmp"
            cat "$tmp" > "$rc"
            rm -f "$tmp"
            ok "已从 ~/.bashrc 移除配置块"
        fi
    fi

    # 2) Starship 配置
    if [ -f "$HOME/.config/starship.toml" ]; then
        if $DRY_RUN; then
            printf '  [dry-run] 将删除 ~/.config/starship.toml（备份到 %s）\n' "$BACKUP_DIR"
        else
            mkdir -p "$BACKUP_DIR"
            mv "$HOME/.config/starship.toml" "$BACKUP_DIR/starship.toml.uninstalled.$(date +%Y%m%d-%H%M%S)"
            ok "已移除 Starship 配置（已备份）"
        fi
    fi

    # 3) 字体
    if [ -d "$HOME/.local/share/fonts/JetBrainsMonoNF" ]; then
        if $DRY_RUN; then
            printf '  [dry-run] 将删除 ~/.local/share/fonts/JetBrainsMonoNF\n'
        else
            rm -rf "$HOME/.local/share/fonts/JetBrainsMonoNF"
            fc-cache -f >/dev/null 2>&1 || true
            ok "已移除 Nerd Font"
        fi
    fi

    # 4) 重启终端辅助脚本（仅删除本脚本创建的）
    local helper="$HOME/.local/bin/restart-terminal"
    if [ -f "$helper" ] && grep -q 'terminal-beautify helper' "$helper"; then
        if $DRY_RUN; then
            printf '  [dry-run] 将删除 %s\n' "$helper"
        else
            rm -f "$helper"
            ok "已移除 restart-terminal"
        fi
    fi

    # 5) 恢复终端原始设置
    if ! $SKIP_COLORS && [ -f "$BACKUP_DIR/original/profile-uuid" ] && have gsettings; then
        local uuid base f key val
        uuid=$(cat "$BACKUP_DIR/original/profile-uuid")
        base="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:$uuid/"
        if gsettings list-keys "$base" >/dev/null 2>&1; then
            for f in "$BACKUP_DIR"/original/key-*; do
                [ -f "$f" ] || continue
                key=${f##*/key-}
                val=$(cat "$f")
                if $DRY_RUN; then
                    printf '  [dry-run] gsettings set %s %s %s\n' "$base" "$key" "$val"
                else
                    gsettings set "$base" "$key" "$val" 2>/dev/null || true
                fi
            done
            ok "已恢复终端原始配色 / 字体设置"
        fi
    elif ! $SKIP_COLORS && have gsettings && gsettings get org.gnome.Terminal.ProfilesList default >/dev/null 2>&1; then
        if ! $DRY_RUN; then
            local uuid base
            uuid=$(gsettings get org.gnome.Terminal.ProfilesList default 2>/dev/null | tr -d "'" || true)
            if [ -n "$uuid" ]; then
                base="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:$uuid/"
                gsettings set "$base" use-theme-colors true 2>/dev/null || true
                gsettings set "$base" use-system-font true 2>/dev/null || true
            fi
        fi
    fi

    echo
    ok "卸载完成。请关闭所有终端窗口后重新打开以恢复原字体。"
    echo "  starship / eza 可执行文件仍保留在 ~/.local/bin，如需删除请手动执行："
    echo "    rm -f ~/.local/bin/starship ~/.local/bin/eza"
}

# ----------------------------- 主流程 -----------------------------------------
main() {
    case "${1:-}" in
        -h|--help) usage; exit 0 ;;
    esac

    while [ $# -gt 0 ]; do
        case "$1" in
            -n|--dry-run)   DRY_RUN=true ;;
            --skip-colors)  SKIP_COLORS=true ;;
            --restart-now)  RESTART_NOW=true ;;
            --uninstall)    DO_UNINSTALL=true ;;
            --font-dir)     shift; FONT_DIR="${1:-}"; [ -n "$FONT_DIR" ] || die "--font-dir 需要目录参数" ;;
            --starship-bin) shift; STARSHIP_BIN_SRC="${1:-}"; [ -n "$STARSHIP_BIN_SRC" ] || die "--starship-bin 需要文件参数" ;;
            --eza-bin)      shift; EZA_BIN_SRC="${1:-}"; [ -n "$EZA_BIN_SRC" ] || die "--eza-bin 需要文件参数" ;;
            -h|--help)      usage; exit 0 ;;
            *) die "未知参数: $1（使用 --help 查看帮助）" ;;
        esac
        shift
    done

    [ "$(uname -s)" = "Linux" ] || die "仅支持 Linux"
    [ -n "${HOME:-}" ] || die "HOME 未设置"
    have bash || die "未找到 bash"
    if ! $DO_UNINSTALL; then
        have fc-cache || die "需要 fontconfig（fc-cache / fc-list），请先安装 fontconfig 后重试"
        have fc-list  || die "需要 fontconfig（fc-cache / fc-list），请先安装 fontconfig 后重试"
    fi

    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64|amd64)  DEB_ARCH=amd64 ;;
        aarch64|arm64) DEB_ARCH=arm64 ;;
        *)             DEB_ARCH="" ;;
    esac

    if have curl; then DL=curl; elif have wget; then DL=wget; else DL=""; fi
    export DL
    if ! $DO_UNINSTALL && [ -z "$DL" ] && [ -z "$VENDOR_DIR" ]; then
        warn "未找到 curl/wget，且没有 vendor/ 目录：将无法联网下载组件"
    fi

    TB_TMP=$(mktemp -d "${TMPDIR:-/tmp}/terminal-beautify.XXXXXX")

    if $DO_UNINSTALL; then
        do_uninstall
        return 0
    fi

    info "开始安装终端美化（Catppuccin Mocha + Starship）"
    if $DRY_RUN; then warn "当前为 dry-run 模式，不会修改任何文件"; fi

    install_fonts
    install_starship
    install_eza
    write_starship_config
    apply_bashrc
    apply_terminal
    write_restart_helper

    echo
    printf '\033[1;32m╭──────────────────────────────────────────────────╮\033[0m\n'
    printf '\033[1;32m│\033[0m  终端美化安装完成                                \033[1;32m│\033[0m\n'
    printf '\033[1;32m╰──────────────────────────────────────────────────╯\033[0m\n'
    echo "  字体     : $FONT_FAMILY $FONT_SIZE"
    echo "  提示符   : Starship + Catppuccin Mocha"
    echo "  eza      : ls / ll / la / lt 已带图标"
    echo "  备份目录 : $BACKUP_DIR"
    echo
    echo "  首次安装后必须重启终端，字体才能加载："
    echo "    1) 关闭所有终端窗口后重新打开；或"
    echo "    2) 运行 ~/.local/bin/restart-terminal（会关闭所有终端窗口）"
    echo
    echo "  验证命令:  starship --version && fc-list | grep 'JetBrainsMono Nerd Font Mono' | head -1"
    echo

    if $RESTART_NOW && ! $DRY_RUN; then
        info "5 秒后自动重启终端 ..."
        setsid "$HOME/.local/bin/restart-terminal" >/dev/null 2>&1 &
    fi
}

main "$@"

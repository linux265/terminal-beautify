# 终端美化一键安装（Catppuccin Mocha + Starship + Nerd Font + eza）

本目录包含一套**可迁移、可重复执行**的终端美化方案。在一台新机器上运行 `install.sh`，即可复现以下效果：

- GNOME Terminal 使用 **Catppuccin Mocha** 配色（背景、前景、16 色调色板、光标）
- 终端字体为 **JetBrainsMono Nerd Font Mono 11**
- **Starship** 提示符：Catppuccin Powerline 色带、系统图标、时间、Git 分支/状态
- **eza** 替代 `ls`：文件/文件夹图标、Git 状态、树形查看
- `.bashrc` 中启用历史记录优化、常用别名、用户级 `~/.local/bin` PATH

全部改动都在用户目录内，**不需要 sudo**。`vendor/` 目录已内置 Starship、eza 和 JetBrainsMono Nerd Font，**目标机器无需联网即可完成安装**（x86_64 架构；其他架构会自动改为联网下载）。

---

## 效果预览

![终端美化效果封面](docs/images/00-cover.png)

*安装前后对比，同一台机器、同一个目录。完整图文见 [docs/article.md](docs/article.md) 与 [带样式的 HTML 版](docs/article.html)。*

**安装前** —— 默认的 Linux Mint 终端：

![安装前：默认 Linux Mint 终端](docs/images/01-before.png)

*系统字体、系统配色，提示符只有用户名和路径，文件没有图标。*

**安装后** —— Starship 色带 + Catppuccin Mocha + eza 图标：

![安装后：Starship 提示符](docs/images/02-prompt.png)

*同一目录的最终效果：系统图标、目录、Git 分支/状态、语言版本、时间和命令耗时都收进一条 Powerline 色带。*

<details>
<summary>更多效果（调色板 / eza 长列表 / eza 目录树）</summary>

![Catppuccin Mocha 调色板](docs/images/03-palette.png)

*Catppuccin Mocha 的 26 种颜色；终端 ANSI 16 色也使用同一套色值。*

![eza 长列表](docs/images/04-eza.png)

*`ll` 的 eza 长列表：图标、权限、大小、Git 状态一屏可见。*

![eza 目录树](docs/images/05-tree.png)

*`lt` 的目录树：两级结构，文件夹优先。*

</details>

---

## 1. 环境要求

| 项目 | 要求 |
|---|---|
| 系统 | Debian / Ubuntu / Linux Mint 等 Debian 系发行版 |
| 终端 | **GNOME Terminal**（Mint 默认即是；其他终端可只安装字体和提示符，见第 8 节） |
| Shell | bash |
| 网络 | 可选。目录自带 `vendor/` 时可完全离线安装；缺少 vendor 或架构不匹配时才需要联网 |
| 依赖 | `curl` 或 `wget`（仅联网回退时需要）、`fontconfig`（`fc-cache`/`fc-list`）、bash |
| 权限 | 普通用户，无需 sudo |

> 已在 Linux Mint 22.3（Ubuntu 24.04 基础）+ GNOME Terminal 3.52 上完整验证。

---

## 2. 快速开始（新机器）

把整个 `terminal-beautify/` 目录复制到新机器（U 盘、scp、网盘均可），保留其中的 `vendor/`，然后：

```bash
cd terminal-beautify

# 建议先预览，不做任何修改
bash install.sh --dry-run

# 正式安装（优先使用 vendor/，不需要联网）
bash install.sh
```

> `vendor/` 中的 starship、eza 为 x86_64 版本，字体为全平台通用。若目标机器是 ARM 等架构，脚本会自动跳过不匹配的二进制并尝试联网安装；也可以先使用下面的 `--starship-bin` / `--eza-bin` 指定对应架构的文件。

**安装完成后必须重启终端**（这是本方案唯一容易踩的坑）：

- 关闭**所有**终端窗口，再重新打开；或
- 运行 `~/.local/bin/restart-terminal`（有 5 秒倒计时，会关闭所有终端窗口）。

原因：`gnome-terminal-server` 进程在启动时缓存字体列表。字体是在该进程启动之后才安装的，不重启服务就仍然显示旧字体 / 方块图标。

安装完成后打开新终端，应看到：

```
󰣭 linux265  ~     main    18:10   ❯
```

并且执行 `ll` 时文件夹、常见文件类型都带真实图标。

---

## 3. 离线迁移（目标机器无法访问外网）

**通常不需要额外准备**：直接复制整个 `terminal-beautify/` 目录（包含 `vendor/`）到新机器，运行 `bash install.sh` 即可。脚本会优先使用：

- `vendor/fonts/` 中的 8 个字体
- `vendor/starship`
- `vendor/eza`

如果需要使用外部或自定义版本的二进制/字体，也可以显式指定：

```bash
# 从旧机器准备外部文件（可选）
mkdir -p ~/tb-offline
cp ~/.local/bin/starship ~/.local/bin/eza ~/tb-offline/
cp -r ~/.local/share/fonts/JetBrainsMonoNF ~/tb-offline/fonts

# 新机器
cd terminal-beautify
bash install.sh \
  --font-dir ~/tb-offline/fonts \
  --starship-bin ~/tb-offline/starship \
  --eza-bin ~/tb-offline/eza
```

如果旧机器和目标机器都是 x86_64 Linux，这些二进制可以直接使用；脚本会验证能否运行。

---

## 4. 参数说明

```text
bash install.sh [选项]

  -n, --dry-run          只预览将要执行的改动，不做任何修改
      --skip-colors      不修改 GNOME Terminal 的配色和字体
                         （用于非 GNOME Terminal、远程服务器等场景）
      --font-dir DIR     从本地目录安装 Nerd Font（离线场景）
      --starship-bin FILE 使用本地 starship 二进制（离线迁移）
      --eza-bin FILE     使用本地 eza 二进制（离线迁移）
      --restart-now      安装完成后自动重启终端（会关闭所有终端窗口！）
      --uninstall        卸载美化配置（保留 starship / eza 可执行文件）
  -h, --help             显示帮助
```

脚本是**幂等**的：重复执行不会产生重复的 `.bashrc` 配置块，已安装的字体、starship、eza 会被检测并跳过。

---

## 5. 安装内容清单

| 路径 | 说明 |
|---|---|
| `~/.local/share/fonts/JetBrainsMonoNF/` | 8 个 JetBrainsMono Nerd Font 字体文件（Mono / 非 Mono，各 4 字重） |
| `~/.local/bin/starship` | Starship 提示符二进制（≥ 1.22） |
| `~/.local/bin/eza` | eza 二进制（带图标 ls） |
| `~/.local/bin/restart-terminal` | 重启终端服务的辅助脚本 |
| `~/.config/starship.toml` | Catppuccin Powerline 风格提示符配置 |
| `~/.bashrc` | 追加一个 `# >>> terminal-beautify >>>` 标记块 |
| GNOME Terminal profile | 背景/前景/16 色/光标/字体/无限回滚 |
| `~/.config/terminal-beautify/` | 备份目录（原终端设置、原 `.bashrc`、原 starship 配置） |

安装时不会修改系统目录，也不会安装系统级软件包。

> `vendor/` 是本安装包自带的离线来源（starship、eza、8 个字体），脚本只会把需要的文件复制到上表对应的用户目录，不会把 vendor 安装到系统。

### GNOME Terminal 写入的具体值

- `use-theme-colors = false`
- `background-color = #1e1e2e`
- `foreground-color = #cdd6f4`
- `bold-color = #cdd6f4`
- 光标：背景 `#f5e0dc`，前景 `#1e1e2e`
- 调色板：Catppuccin Mocha 16 色（见第 9 节）
- `scrollback-unlimited = true`
- `font = JetBrainsMono Nerd Font Mono 11`
- `use-system-font = false`

只修改**默认 profile**，不会新建一堆 profile（除非系统原本一个都没有）。

---

## 6. 验证安装

打开新终端后执行：

```bash
# 字体已被 fontconfig 识别
fc-list | grep -i 'JetBrainsMono Nerd Font Mono' | head -3

# Starship 版本与配置自检（应无报错/警告）
starship --version
STARSHIP_LOG=warn starship prompt >/dev/null

# 图标与颜色
ll
starship timings
```

预期：

- 提示符左侧有系统图标，后面是连续的 Catppuccin 色带；
- 提示符显示当前目录、Git 分支（在 git 仓库中）、时间；
- `ll` 输出中目录、`.md`、`.sh`、图片等带对应图标，不再出现 `E5FF`、`F15B`、`E0B0` 之类的方块码；
- `starship timings` 各模块耗时正常（通常几毫秒）。

---

## 7. 自定义

编辑 `install.sh` 顶部参数后重新执行：

```bash
FONT_FAMILY="JetBrainsMono Nerd Font Mono"
FONT_SIZE=11
MIN_STARSHIP="1.22.0"

C_BASE="#1e1e2e"       # 背景
C_TEXT="#cdd6f4"       # 前景
C_ROSEWATER="#f5e0dc"  # 光标
PALETTE_GSET="..."     # 16 色调色板
```

- **改字体大小**：改 `FONT_SIZE`，重跑脚本。
- **改配色**：改 `C_BASE` / `C_TEXT` / `C_ROSEWATER` / `PALETTE_GSET`，重跑脚本。
- **改提示符布局**：直接编辑 `~/.config/starship.toml`；重跑脚本会用脚本内置版本覆盖它（覆盖前自动备份）。
- **新增/修改别名**：编辑 `install.sh` 中的 `BASHRC_BLOCK`，重跑脚本会替换旧配置块。

---

## 8. 其他终端（非 GNOME Terminal）

脚本的 `--skip-colors` 会跳过终端配色，但仍会安装字体、Starship、eza 和 `.bashrc` 配置。

其他终端需要手动设置两样东西：

1. **字体**：选择 `JetBrainsMono Nerd Font Mono`，字号 11（或按喜好）。
2. **配色**：使用下面的 Catppuccin Mocha 16 色（按 ANSI 顺序：Black, Red, Green, Yellow, Blue, Magenta, Cyan, White, Bright Black … Bright White）：

| ANSI | 颜色 | ANSI | 颜色 |
|---|---|---|---|
| Black | `#45475a` | Bright Black | `#585b70` |
| Red | `#f38ba8` | Bright Red | `#f38ba8` |
| Green | `#a6e3a1` | Bright Green | `#a6e3a1` |
| Yellow | `#f9e2af` | Bright Yellow | `#f9e2af` |
| Blue | `#89b4fa` | Bright Blue | `#89b4fa` |
| Magenta | `#f5c2e7` | Bright Magenta | `#f5c2e7` |
| Cyan | `#94e2d5` | Bright Cyan | `#94e2d5` |
| White | `#bac2de` | Bright White | `#a6adc8` |

背景 `#1e1e2e`，前景 `#cdd6f4`，光标 `#f5e0dc`。

> 提示符本身使用的就是 ANSI 颜色（通过 Starship 调色板映射），所以只要终端调色板是 Catppuccin Mocha，提示符色带就会正确。

---

## 9. 卸载 / 回滚

```bash
bash install.sh --uninstall
```

会执行：

- 从 `~/.bashrc` 删除 `# >>> terminal-beautify >>>` 标记块；
- 删除 `~/.config/starship.toml`（先备份到 `~/.config/terminal-beautify/`）；
- 删除 `~/.local/share/fonts/JetBrainsMonoNF` 并刷新字体缓存；
- 删除 `~/.local/bin/restart-terminal`；
- 如果首次安装时保存过原始终端设置，则恢复到安装前的配色/字体；
- 保留 `~/.local/bin/starship` 和 `~/.local/bin/eza`（如需彻底删除见下方）。

彻底删除：

```bash
rm -f ~/.local/bin/starship ~/.local/bin/eza
rm -rf ~/.config/terminal-beautify
```

卸载后同样需要关闭所有终端窗口再打开，旧字体才会恢复。

**手动恢复终端设置**（如果备份丢失）：

```bash
PROFILE=$(gsettings get org.gnome.Terminal.ProfilesList default | tr -d "'")
BASE="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:$PROFILE/"
gsettings set "$BASE" use-theme-colors true
gsettings set "$BASE" use-system-font true
gsettings reset "$BASE" background-color
gsettings reset "$BASE" foreground-color
gsettings reset "$BASE" palette
```

---

## 10. 常见问题（Troubleshooting）

### 10.1 字体 / 图标显示成方块或 `E5FF`、`E0B0` 之类的码

**不是配置写错了，而是终端服务进程字体缓存没刷新。** 安装字体时 `gnome-terminal-server` 已经在运行，它不会重新扫描字体。

处理：

```bash
# 关闭所有终端窗口，或执行：
~/.local/bin/restart-terminal
```

重启后如果仍未生效，检查：

```bash
gsettings get org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:$(gsettings get org.gnome.Terminal.ProfilesList default | tr -d "'")/ font
gsettings get org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:$(gsettings get org.gnome.Terminal.ProfilesList default | tr -d "'")/ use-system-font
fc-match "JetBrainsMono Nerd Font Mono"
```

应分别输出 `'JetBrainsMono Nerd Font Mono 11'`、`false`，并且 `fc-match` 解析到 JetBrainsMono。

### 10.2 颜色没变

- 确认当前用的是 GNOME Terminal（Mint 菜单里的“终端”）。
- 确认修改的是默认 profile：
  ```bash
  gsettings get org.gnome.Terminal.ProfilesList default
  ```
- 在终端“首选项 → 配置文件 → 颜色”中确认“使用系统主题颜色”已关闭。
- 若使用 Tilix / Kitty / Alacritty 等，请按第 8 节手动配置。

### 10.3 Starship 提示符不显示 / 有警告

- 确认版本 ≥ 1.22（调色板功能所需）：
  ```bash
  starship --version
  ```
- 检查 `~/.bashrc` 末尾是否有标记块，且 `starship` 在 PATH 中：
  ```bash
  tail -40 ~/.bashrc
  command -v starship
  ```
- 配置自检：
  ```bash
  STARSHIP_LOG=warn starship prompt >/dev/null
  ```
- 脚本在覆盖 `~/.config/starship.toml` 前会备份到 `~/.config/terminal-beautify/backups/`。

### 10.4 下载失败

脚本会优先使用本目录的 `vendor/`；只有 vendor 缺失或二进制架构不匹配时才会联网。联网时按以下顺序尝试：

- 字体：Gitee 镜像 → GitHub raw → GitHub Release 字体包
- Starship：阿里云 / 清华 Ubuntu、Debian 源中的 deb → GitHub Release
- eza：GitHub Release（静态自包含）→ `apt-get download` deb → 软件源 deb

如果 GitHub 完全不可达，最稳妥的方式是直接使用本目录自带的 `vendor/`，或从另一台机器准备文件：

```bash
bash install.sh --font-dir /path/to/fonts --starship-bin /path/to/starship --eza-bin /path/to/eza
```

也可手动安装 Starship（https://starship.rs）后重跑脚本，脚本会检测并跳过。

> Ubuntu 的 eza deb 依赖 `libgit2`，部分最小化系统没有该库，因此脚本优先使用 vendor 或 GitHub 的自包含二进制。内置 `vendor/eza` 已在本机验证可用，推荐保留。

### 10.5 为什么不需要 sudo？

所有文件都放在用户目录：

- 字体 → `~/.local/share/fonts`
- 可执行文件 → `~/.local/bin`
- 配置 → `~/.config`、`~/.bashrc`
- 终端配色 → 当前用户的 dconf

---

## 11. 目录结构

```text
terminal-beautify/
├── install.sh          # 一键安装 / 预览 / 卸载（内嵌 starship.toml，约 36KB）
├── README.md           # 本文档
└── vendor/             # 离线安装源（约 29MB）
    ├── README.md       # 版本、架构与许可说明
    ├── starship        # Starship 1.22.1（x86_64）
    ├── eza             # eza 0.23.5（x86_64）
    └── fonts/          # 8 个 JetBrainsMono Nerd Font TTF（全平台通用）
```

`install.sh` 内嵌了完整的 `starship.toml`，不需要额外配置文件。

> `vendor/` 是实现“完全离线复现”的关键。复制安装包时请一并保留；删除它后脚本仍可联网安装，但 eza 的 GitHub 回退在部分网络下可能不稳定。

---

## 12. 迁移到新机器的推荐流程

```bash
# 旧机器
cd ~
tar czf terminal-beautify.tar.gz terminal-beautify

# 新机器
tar xzf terminal-beautify.tar.gz
cd terminal-beautify
bash install.sh --dry-run     # 先看计划
bash install.sh               # 直接安装（优先用 vendor/，无需联网）
```

只有当你想使用外部版本的 starship / eza / 字体时，才需要额外传参：

```bash
bash install.sh --font-dir /path/to/fonts \
  --starship-bin /path/to/starship --eza-bin /path/to/eza
```

最后：**关闭所有终端窗口，重新打开**（或运行 `~/.local/bin/restart-terminal`）。

---

## 13. 致谢

- [Catppuccin](https://github.com/catppuccin/catppuccin) — 配色方案
- [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts) — JetBrainsMono Nerd Font（SIL OFL 1.1）
- [Starship](https://starship.rs/) — 跨 shell 提示符（ISC License）
- [eza](https://github.com/eza-community/eza) — 现代化的 ls（MIT License）

脚本本身可自由修改、分发。

# vendor 目录说明

本目录是 `install.sh` 的离线安装源。脚本会优先从这里复制文件到用户目录，因此**新机器无需联网**即可复现整套终端美化。

| 文件/目录 | 版本 | 架构 | 许可 |
|---|---|---|---|
| `starship` | 1.22.1 | x86_64 Linux | ISC |
| `eza` | 0.23.5（`+git`） | x86_64 Linux | MIT |
| `fonts/*.ttf` | JetBrainsMono Nerd Font（8 字重/变体） | 全平台 | SIL OFL 1.1 |

- Starship: <https://github.com/starship/starship>
- eza: <https://github.com/eza-community/eza>
- Nerd Fonts: <https://github.com/ryanoasis/nerd-fonts>
- JetBrains Mono: <https://www.jetbrains.com/lp/mono/>

在 ARM（aarch64）等非 x86_64 机器上，脚本会检测到内置二进制无法运行，自动改为联网下载对应架构的版本；字体可以直接复用。

如需使用自己编译或下载的版本，可删除/替换此目录中的文件，或使用安装脚本的 `--starship-bin` / `--eza-bin` / `--font-dir` 参数。

# macOS Dotfiles

AeroSpace · SketchyBar · Ghostty · tmux · zsh + Starship · Neovim · OpenCode — one
**Zacess High Contrast** palette (black, yellow accent), rounded pills everywhere, and a
clean home folder.

![preview](assets/preview.png)

```bash
git clone https://github.com/farhanakhtar0x66/dotfiles.git ~/Coding/Dotfiles && ~/Coding/Dotfiles/install.sh
```

| Part | Where | Notes |
|---|---|---|
| Clean home | `home/` | `~` keeps only macOS folders, `.config`, `.extra`, `.zshenv`. See `home/RULE.md`. |
| Shell | `zsh/`, `starship.toml` | no framework, ~30ms; one-line pill prompt, full path |
| tmux | `tmux/tmux.conf` | prefix `Ctrl-a`; split pills on a transparent top bar |
| Bar | `sketchybar/` | icons are pre-rendered, pixel-centred PNGs (`helpers/render_icons.py`) |
| Wallpaper | `selene/` | dithered, slowly turning moons and planets; built from source into `~/Applications` |
| Editor | `nvim/` | lazy.nvim, ~15ms; LSP for Rust/Zig/C/C++/Python, CP tools, OpenCode panel |
| AI | `opencode/` | junior-dev rules + skill, free model choice |
| Themes | `bat/ btop/ eza/ yazi/ lazygit/ zed/ ghostty/` | Zacess palette |

Keys and checks: [TESTING.md](TESTING.md). Uninstall: `./install.sh --uninstall`.

MIT licensed.

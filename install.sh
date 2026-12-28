#!/usr/bin/env bash
# Dotfiles installer for macOS: packages, symlinks into ~/.config, clean-home rule, helpers.
#   ./install.sh            install / update (idempotent)
#   ./install.sh --uninstall remove the symlinks this repo created
set -euo pipefail
[[ $(uname -s) == Darwin ]] || { echo "macOS only" >&2; exit 1; }
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CFG="$HOME/.config"
BACKUP="$HOME/.extra/dotfiles-backup/$(date +%Y%m%d_%H%M%S)"
ok()   { printf '\033[1;32m✓\033[0m %s\n' "$*"; }
info() { printf '\033[1;34m•\033[0m %s\n' "$*"; }

# repo path → target. Order doesn't matter.
LINKS=(
  aerospace/aerospace.toml:$CFG/aerospace/aerospace.toml
  borders/bordersrc:$CFG/borders/bordersrc
  bat/config:$CFG/bat/config
  btop/zacess.theme:$CFG/btop/themes/zacess.theme
  clangd:$CFG/clangd
  eza/theme.yml:$CFG/eza/theme.yml
  fastfetch:$CFG/fastfetch
  ghostty/config.ghostty:$CFG/ghostty/config.ghostty
  home:$CFG/home
  lazygit:$CFG/lazygit
  nvim:$CFG/nvim
  opencode/AGENTS.md:$CFG/opencode/AGENTS.md
  opencode/cli.json:$CFG/opencode/cli.json
  opencode/opencode.json:$CFG/opencode/opencode.json
  opencode/skills:$CFG/opencode/skills
  sketchybar:$CFG/sketchybar
  starship.toml:$CFG/starship.toml
  tmux/tmux.conf:$CFG/tmux/tmux.conf
  yazi/theme.toml:$CFG/yazi/theme.toml
  zed/themes/zacess.json:$CFG/zed/themes/zacess.json
  zsh/.zshrc:$CFG/zsh/.zshrc
  zsh/.zprofile:$CFG/zsh/.zprofile
)

link() {   # src dst: back up anything else that's there, then symlink
  local src=$1 dst=$2
  [[ -L $dst && $(readlink "$dst") == "$src" ]] && return
  if [[ -e $dst || -L $dst ]]; then mkdir -p "$BACKUP"; mv "$dst" "$BACKUP/"; info "backed up $dst"; fi
  mkdir -p "$(dirname "$dst")"; ln -s "$src" "$dst"; ok "linked $dst"
}

if [[ ${1:-} == --uninstall ]]; then
  for l in "${LINKS[@]}"; do d=${l#*:}; [[ -L $d && $(readlink "$d") == "$REPO"/* ]] && rm "$d" && ok "removed $d"; done
  for p in "$REPO"/home/launchd/*.plist; do n=$(basename "$p" .plist); launchctl bootout "gui/$(id -u)/$n" 2>/dev/null || true; rm -f "$HOME/Library/LaunchAgents/$n.plist"; done
  pkill -x Selene || true; "$HOME/Applications/Selene.app/Contents/MacOS/Selene" --restore-wallpaper 2>/dev/null || true
  rm -rf "$HOME/Applications/Selene.app"
  exit 0
fi

info "packages"
command -v brew >/dev/null || /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
brew tap FelixKratz/formulae >/dev/null 2>&1 || true
brew install -q sketchybar borders starship fastfetch tmux media-control jq zsh-autosuggestions \
  zsh-syntax-highlighting eza fd ripgrep btop yazi fzf zoxide bat lazygit neovim tree-sitter-cli llvm zig zls uv opencode
brew install -q --cask nikitabobko/tap/aerospace ghostty font-jetbrains-mono-nerd-font font-sketchybar-app-font

info "symlinks"
for l in "${LINKS[@]}"; do link "$REPO/${l%%:*}" "${l#*:}"; done
link "$CFG/clangd" "$HOME/Library/Preferences/clangd"       # macOS clangd reads here
cmp -s "$REPO/home/zshenv" "$HOME/.zshenv" || { [[ -e $HOME/.zshenv ]] && mkdir -p "$BACKUP" && mv "$HOME/.zshenv" "$BACKUP/"; cp "$REPO/home/zshenv" "$HOME/.zshenv"; ok "wrote ~/.zshenv"; }

info "clean-home rule"
for p in "$REPO"/home/launchd/*.plist; do
  n=$(basename "$p"); sed "s#HOME_DIR#$HOME#g" "$p" > "$HOME/Library/LaunchAgents/$n"
  launchctl bootout "gui/$(id -u)/${n%.plist}" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/$n" && ok "loaded ${n%.plist}"
done
/bin/zsh -f "$REPO/home/tidy"

info "helpers"
mkdir -p "$HOME/.extra/bin"
clang -O2 -o "$HOME/.extra/bin/rawmax" "$REPO/brightness/rawmax.c" -framework CoreGraphics && ok rawmax
clang -O2 -o "$HOME/.extra/bin/sysstat" "$REPO/sketchybar/helpers/sysstat.c" && ok sysstat
SELENE="$HOME/Applications/Selene.app"   # live wallpaper; rebuilt only when its source changed
if [[ ! -d $SELENE || -n $(find "$REPO/selene" -name '*.swift' -newer "$SELENE/Contents/MacOS/Selene" -o -name build.sh -newer "$SELENE/Contents/MacOS/Selene") ]]; then
  "$REPO/selene/build.sh" "$HOME/Applications" >/dev/null && ok "selene wallpaper"
  pkill -x Selene && sleep 1 || true
fi
pgrep -xq Selene || open -g "$SELENE"   # opening a running copy would pop up its gallery
uv run -q --with pillow --with fonttools python "$REPO/sketchybar/helpers/render_icons.py" \
  "$REPO/sketchybar/icons" "$HOME/.extra/cache/sketchybar/apps" && ok "bar icons"
[[ -d $CFG/tmux/plugins/tpm ]] || git clone -q https://github.com/tmux-plugins/tpm "$CFG/tmux/plugins/tpm"
"$CFG/tmux/plugins/tpm/bin/install_plugins" >/dev/null 2>&1 || true
nvim --headless "+Lazy! sync" +qa >/dev/null 2>&1 && ok "neovim plugins"

ok "done — open a new Ghostty window; run: sketchybar --reload"

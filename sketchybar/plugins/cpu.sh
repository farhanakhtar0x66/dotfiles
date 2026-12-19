#!/bin/zsh -f
# CPU + RAM from one ~4ms sysstat call (helpers/sysstat.c, built into ~/.extra/bin)
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"; handle_hover
read -r cpu ram <<< "$(${XDG_BIN_HOME:-$HOME/.extra/bin}/sysstat 2>/dev/null)"
[[ -n $cpu ]] || exit 0
sketchybar --set cpu icon="${(l:2::0:)cpu}%" --set ram icon="$ram GB"

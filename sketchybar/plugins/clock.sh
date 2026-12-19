#!/bin/zsh -f
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"; handle_hover
zmodload zsh/datetime; strftime -s t '%d %b %I:%M %p'
sketchybar --set $NAME label="$t"

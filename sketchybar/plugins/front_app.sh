#!/bin/zsh -f
# App name + its pre-rendered app-font icon
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"; handle_hover
[[ $SENDER == front_app_switched ]] || INFO=$(aerospace list-windows --focused --format '%{app-name}' 2>/dev/null)
[[ -n $INFO ]] || exit 0
source $CONFIG_DIR/helpers/app_icon.sh; app_icon "$INFO"
img=$APP_ICONS/${${REPLY#:}%:}.png; [[ -f $img ]] || img=$APP_ICONS/default.png
sketchybar --set $NAME icon="$INFO" label.background.image="$img"

#!/bin/zsh -f
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"; handle_hover
info=$(pmset -g batt); [[ $info =~ '([0-9]+)%' ]] || exit 0; p=$match[1]
if   [[ $info == *"AC Power"* ]]; then i=bat_charging c=$GREEN
elif (( p >= 90 )); then i=bat_100 c=$GREEN
elif (( p >= 70 )); then i=bat_80 c=$GREEN
elif (( p >= 45 )); then i=bat_60 c=$BLUE
elif (( p >= 25 )); then i=bat_40 c=$PEACH
elif (( p >= 10 )); then i=bat_20 c=$RED
else i=bat_low c=$RED; fi
sketchybar --animate tanh $VALUE_ANIMATION_FRAMES --set $NAME icon.background.image=$ICONS/$i.png icon.background.color=$c label="$p%"

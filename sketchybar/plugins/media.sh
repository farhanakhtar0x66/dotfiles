#!/bin/zsh -f
# State pushed by helpers/media_stream.sh; on startup/wake ask media-control once.
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"; handle_hover
if (( ${+MEDIA_TITLE} )); then t=$MEDIA_TITLE p=$MEDIA_PLAYING
else IFS=$'\x1f' read -r t p <<< "$(media-control get --no-artwork 2>/dev/null | jq -r '[(.title // ""), ((.playing // false)|tostring)] | join("\u001f")' 2>/dev/null)"; fi
if   [[ -n $t && $p == true ]]; then a=(music.png "$t" $GREEN)
elif [[ -n $t ]]; then a=(pause.png "$t" $YELLOW)
else a=(music.png Offline $INACTIVE_COLOR); fi
sketchybar --animate sin $VALUE_ANIMATION_FRAMES --set $NAME icon.background.image=$ICONS/$a[1] label="$a[2]" icon.background.color=$a[3]

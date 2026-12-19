#!/bin/zsh -f
# en0 throughput, sampled every 2s
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"; handle_hover
f=${TMPDIR:-/tmp}/sketchybar.netbytes
b=$(netstat -ibn | awk '/en0/ && /Link/ {print $7; exit}')
if [[ $b != <-> ]]; then
  sketchybar --set $NAME label=offline icon.background.image=$ICONS/wifi_off.png icon.background.color=$INACTIVE_COLOR; exit 0
fi
[[ -r $f ]] && o=$(<$f); print $b >| $f
[[ $o == <-> ]] && (( b >= o )) || exit 0
(( s = (b - o) / 2 ))
if (( s > 1048576 )); then printf -v l '%.1f MB/s' $(( s / 1048576.0 ))
elif (( s > 1024 )); then printf -v l '%d KB/s' $(( s / 1024 ))
else l="$s B/s"; fi
sketchybar --set $NAME label="$l" icon.background.image=$ICONS/wifi.png icon.background.color=$SAPPHIRE

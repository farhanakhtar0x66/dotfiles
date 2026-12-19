#!/bin/zsh -f
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"; handle_hover
paint() {
  local i=vol_high; (( $1 == 0 )) && i=vol_mute || { (( $1 < 34 )) && i=vol_low || { (( $1 < 67 )) && i=vol_med } }
  sketchybar --set $NAME icon.background.image=$ICONS/$i.png label="$1%"
}
case $SENDER in
  volume_change) paint $INFO ;;
  mouse.scrolled)
    v=$(osascript -e 'output volume of (get volume settings)')
    (( v += ${SCROLL_DELTA:-0} > 0 ? 5 : -5, v = v > 100 ? 100 : v < 0 ? 0 : v ))
    osascript -e "set volume output volume $v" ;;
  *) paint $(osascript -e 'output volume of (get volume settings)') ;;
esac

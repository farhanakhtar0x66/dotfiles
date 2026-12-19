#!/usr/bin/env bash
# Palette, fonts, geometry. Sourced by sketchybarrc and every plugin.
export CONFIG_DIR="${CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/sketchybar}"
export PATH="$HOME/.extra/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
export BAR_COLOR=0xa6000000 SURFACE_COLOR=0xe61a1a1a PILL_ACTIVE=0xf0333333
export TEXT_COLOR=0xffffffff INACTIVE_COLOR=0xff8a8a8a ICON_DARK_COLOR=0xff000000
export YELLOW=0xfff5c400 PEACH=0xfff5c400 GREEN=0xff26f444 BLUE=0xff8fd0ff
export MAUVE=0xfff2a6ff SAPPHIRE=0xff00f4e0 RED=0xffff9e94
export FONT_TEXT="JetBrainsMono Nerd Font:Bold:14.0"
export HOVER_ANIMATION_FRAMES=10 VALUE_ANIMATION_FRAMES=12 WORKSPACE_CURVE=sin WORKSPACE_ANIMATION_FRAMES=14

# Icons are pre-rendered, pixel-centred PNGs (helpers/render_icons.py). Text offsets are
# measured: JetBrains Mono sits 1pt low in a 30pt pill and leaves 1pt more ink space on
# its left, hence TEXT_Y=1 and 11/12pt padding.
export PILL=30 BADGE_W=34 WS_BADGE=30 TEXT_PAD=11 TEXT_Y=1
export ICONS="$CONFIG_DIR/icons" APP_ICONS="${XDG_CACHE_HOME:-$HOME/.extra/cache}/sketchybar/apps"

badge_args() {   # $1 = icon|label slot, $2 = png → turn that slot into an image badge
  echo "$1=" "$1.width=$BADGE_W" "$1.padding_left=0" "$1.padding_right=0" \
       "$1.background.drawing=on" "$1.background.height=$PILL" "$1.background.corner_radius=10" \
       "$1.background.image=$2" "$1.background.image.scale=0.5" "$1.background.image.drawing=on"
}

handle_hover() {   # every plugin calls this first
  case "$SENDER" in
    mouse.entered) sketchybar --animate sin $HOVER_ANIMATION_FRAMES --set "$NAME" background.color=$PILL_ACTIVE; exit 0 ;;
    mouse.exited)  sketchybar --animate sin $HOVER_ANIMATION_FRAMES --set "$NAME" background.color=$SURFACE_COLOR; exit 0 ;;
  esac
}

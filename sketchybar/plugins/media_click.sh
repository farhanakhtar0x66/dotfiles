#!/bin/zsh -f
export PATH="/opt/homebrew/bin:$PATH"
media-control toggle-play-pause; sleep 0.2
NAME=media SENDER=forced ${CONFIG_DIR:-$HOME/.config/sketchybar}/plugins/media.sh

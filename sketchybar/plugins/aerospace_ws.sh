#!/bin/zsh -f
# Workspace pills. A workspace switch repaints from cache immediately (no aerospace query
# first); window changes refresh the app list, debounced and one at a time.
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"
source $CONFIG_DIR/helpers/app_icon.sh
zmodload zsh/zselect
KEEP=5                                       # 1-5 always shown; 6-9 while focused or in use
ST=${TMPDIR:-/tmp}/sketchybar-ws; mkdir -p $ST
FOCUS=$ST/focus APPS=$ST/apps LOCK=$ST/lock DIRTY=$ST/dirty

paint() {   # $1=1 → animate
  local f s i n l v; local -A apps; local -a a list
  read -r f < $FOCUS 2>/dev/null
  [[ -r $APPS ]] && while IFS=$'\t' read -r s l; do apps[$s]=$l; done < $APPS
  (( $1 )) && a=(--animate $WORKSPACE_CURVE $WORKSPACE_ANIMATION_FRAMES)
  for s in {1..9}; do
    list=(${=apps[$s]}); n=$(( $#list < 4 ? $#list : 4 ))
    if [[ $s == $f ]]; then
      v=$( (( n )) && echo on || echo off )
      a+=(--set space.$s.sp drawing=on --set space.$s drawing=on icon.background.color=$PEACH
          icon.background.image=$ICONS/ws_${s}_dark.png --set space.$s.gl drawing=$v --set space.$s.gr drawing=$v
          --set space.$s.pill background.color=$SURFACE_COLOR)
      for i in 1 2 3 4; do
        if (( i <= n )); then
          l=$APP_ICONS/small/$list[i].png; [[ -f $l ]] || l=$APP_ICONS/small/default.png
          a+=(--set space.$s.a$i drawing=on label.background.image=$l)
        else a+=(--set space.$s.a$i drawing=off); fi
      done
    else
      v=$( (( s <= KEEP || n )) && echo on || echo off )
      a+=(--set space.$s.sp drawing=$v --set space.$s drawing=$v icon.background.color=$SURFACE_COLOR
          icon.background.image=$ICONS/ws_${s}_light.png --set space.$s.gl drawing=off --set space.$s.gr drawing=off
          --set space.$s.pill background.color=0x00000000)
      for i in 1 2 3 4; do a+=(--set space.$s.a$i drawing=off); done
    fi
  done
  sketchybar $a
}

refresh() {   # one aerospace call → per-workspace app slugs; sets changed=1 if different
  local r w out; local -A acc
  for r in ${(ou)${(f)"$(aerospace list-windows --all --format '%{workspace}|%{app-name}' 2>/dev/null)"}}; do
    w=${r%%|*}; [[ $w == [1-9] ]] || continue
    app_icon "${r#*|}"; acc[$w]+="${acc[$w]:+ }${${REPLY#:}%:}"
  done
  for w in ${(ko)acc}; do out+="$w"$'\t'"${acc[$w]}"$'\n'; done
  changed=0
  [[ ${out%$'\n'} != "$(<$APPS 2>/dev/null)" ]] && { changed=1; print -rn -- $out >| $APPS }
}

focused() { aerospace list-workspaces --focused 2>/dev/null }

case $SENDER in
  aerospace_workspace_change)
    print -r -- ${FOCUSED_WORKSPACE:-$(focused)} >| $FOCUS; paint 1
    r=$(focused); [[ -n $r && $r != $(<$FOCUS) ]] && { print -r -- $r >| $FOCUS; paint 1 } ;;
  forced|'')   # startup / reload: paint now, never behind the lock
    print -r -- "$(focused)" >| $FOCUS; refresh; paint 0 ;;
  *)
    [[ -n $LOCK(#qN/mm+1) ]] && rmdir $LOCK
    mkdir $LOCK 2>/dev/null || { : >| $DIRTY; exit 0 }
    while :; do
      rm -f $DIRTY
      [[ $SENDER == space_windows_change ]] && zselect -t 8
      refresh; (( changed )) && paint 0
      [[ -e $DIRTY ]] || break
    done
    rmdir $LOCK ;;
esac

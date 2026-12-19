# ~/.config/zsh/.zshrc — plain zsh, no framework. Profile: ZPROF=1 zsh -i -c exit
[[ -n $ZPROF ]] && zmodload zsh/zprof

# tmux first (Ghostty only, never nested)
if [[ -z $TMUX && $TERM_PROGRAM == ghostty ]] && (( $+commands[tmux] )); then
  exec tmux new-session -A -s main
fi

HISTFILE=$XDG_STATE_HOME/zsh/history HISTSIZE=50000 SAVEHIST=50000
[[ -d ${HISTFILE:h} ]] || mkdir -p ${HISTFILE:h}
setopt extended_history hist_ignore_all_dups hist_ignore_space hist_reduce_blanks \
       hist_verify share_history auto_cd auto_pushd pushd_ignore_dups pushd_silent \
       interactive_comments no_beep no_flow_control

_zc=$XDG_CACHE_HOME/zsh; [[ -d $_zc ]] || mkdir -p $_zc

# completion: full rebuild at most once a day
fpath=(/opt/homebrew/share/zsh/site-functions $fpath)
autoload -Uz compinit
if [[ -n $_zc/zcompdump(#qN.mh+24) || ! -s $_zc/zcompdump ]]; then
  compinit -i -d $_zc/zcompdump; { zcompile $_zc/zcompdump } &!
else
  compinit -C -d $_zc/zcompdump
fi
zmodload zsh/complist
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path $_zc/compcache
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{yellow}── %d%f'

# Zacess colours
export CLICOLOR=1 GREP_COLORS='mt=1;33'
export LS_COLORS='di=1;34:ln=35:so=31:pi=33:ex=1;32:bd=1;33:cd=1;33:su=1;31:sg=1;31:tw=1;34:ow=1;34'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git'
export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND FZF_ALT_C_COMMAND='fd --type d --hidden --exclude .git'
export FZF_DEFAULT_OPTS="--height=45% --layout=reverse --border=rounded --info=inline-right \
--color=bg:-1,bg+:#0a2552,fg:#e0e0e0,fg+:#ffffff,hl:#f5c400,hl+:#ffe08a,border:#3a3a3a \
--color=header:#8fd0ff,info:#b3b3b3,marker:#26f444,pointer:#f5c400,prompt:#8fd0ff,spinner:#f2a6ff,query:#ffffff,gutter:-1"

# keys
bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search edit-command-line
zle -N up-line-or-beginning-search; zle -N down-line-or-beginning-search; zle -N edit-command-line
bindkey '^[[A' up-line-or-beginning-search '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search '^[OB' down-line-or-beginning-search
bindkey '^[[1;3D' backward-word '^[[1;3C' forward-word '^X^E' edit-command-line
bindkey -M menuselect '^[[Z' reverse-menu-complete
_sudo_toggle() {   # Esc Esc: toggle sudo
  [[ -z $BUFFER ]] && BUFFER=$(fc -ln -1)
  [[ $BUFFER == sudo\ * ]] && BUFFER=${BUFFER#sudo } || BUFFER="sudo $BUFFER"
  CURSOR=${#BUFFER}
}
zle -N _sudo_toggle; bindkey '\e\e' _sudo_toggle

# tool init, cached until the binary changes
_cached() {
  local bin=${commands[$2]} out=$_zc/$1.zsh
  [[ -n $bin ]] || return
  [[ -s $out && $out -nt $bin ]] || "${@:2}" >| $out 2>/dev/null
  source $out
}
_cached starship starship init zsh --print-full-init
_cached zoxide zoxide init zsh
_cached fzf fzf --zsh

ZSH_AUTOSUGGEST_STRATEGY=(history) ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=40 ZSH_AUTOSUGGEST_USE_ASYNC=1
ZSH_AUTOSUGGEST_MANUAL_REHASH=1 ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#6e6e6e'
source /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh 2>/dev/null
ZSH_HIGHLIGHT_MAXLENGTH=300 ZSH_HIGHLIGHT_HIGHLIGHTERS=(main brackets)
if source /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh 2>/dev/null; then
  typeset -A ZSH_HIGHLIGHT_STYLES=(
    command fg=#26f444 builtin fg=#26f444 alias fg=#26f444 function fg=#26f444
    precommand fg=#26f444,underline unknown-token fg=#ff9e94,bold reserved-word fg=#f2a6ff
    path fg=#8fd0ff,underline single-quoted-argument fg=#f5c400 double-quoted-argument fg=#f5c400
    comment fg=#7a7a7a single-hyphen-option fg=#00f4e0 double-hyphen-option fg=#00f4e0
  )
fi

# ls: in ~, hide the clean-home symlinks into ~/.extra
_ls() {
  local a home=0 explicit=0; local -a ign
  for a; do [[ $a == -* ]] && continue; explicit=1; [[ ${a:A} == $HOME ]] && home=1; done
  (( explicit )) || [[ $PWD != $HOME ]] || home=1
  (( home )) && for a in $HOME/.*(N@); do [[ $(readlink $a) == $HOME/.extra/* ]] && ign+=${a:t}; done
  eza --group-directories-first --icons=auto ${ign:+--ignore-glob=${(j:|:)ign}} "$@"
}
alias ls=_ls l='_ls -1' ll='_ls -l --no-permissions --no-user --time-style=relative'
alias la='ll -a' llg='ll -a --git' lt='_ls --tree --level=2 --git-ignore'
alias grep='grep --color=auto' cat='bat --paging=never --style=plain'
alias vim=nvim vi=nvim v=nvim python=python3 lg=lazygit y=yazi ff=fastfetch
alias ..='cd ..' ...='cd ../..' ....='cd ../../..' reload='exec zsh' tidy=~/.config/home/tidy
alias g=git gs='git status -sb' ga='git add' gaa='git add -A' gc='git commit' gcm='git commit -m'
alias gco='git checkout' gsw='git switch' gb='git branch' gd='git diff' gds='git diff --staged'
alias gp='git push' gl='git pull' glog='git log --oneline --graph --decorate -20'
copypath() { print -rn -- ${${1:-.}:A} | pbcopy && print "copied ${${1:-.}:A}" }
mkcd() { mkdir -p -- $1 && cd -- $1 }

# fastfetch greeting in a tmux window's first pane only
[[ -n $TMUX && -z $ZPROF && $(tmux display -p '#{window_panes}') == 1 ]] && (( $+commands[fastfetch] )) && fastfetch

[[ -n $ZPROF ]] && zprof

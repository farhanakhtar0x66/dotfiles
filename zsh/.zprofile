# Login environment. XDG + tool locations come from ~/.config/home/env.sh (via ~/.zshenv).
export HOMEBREW_PREFIX=/opt/homebrew HOMEBREW_CELLAR=/opt/homebrew/Cellar HOMEBREW_REPOSITORY=/opt/homebrew
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_ENV_HINTS=1
export MANPATH="/opt/homebrew/share/man${MANPATH+:$MANPATH}:" INFOPATH="/opt/homebrew/share/info:${INFOPATH:-}"
typeset -U path fpath
path=($XDG_BIN_HOME $CARGO_HOME/bin /opt/homebrew/bin /opt/homebrew/sbin $path)

export EDITOR=nvim VISUAL=nvim MANPAGER='nvim +Man!' PAGER=less LESS='-R -F -i -M'
export SHELL_SESSIONS_DISABLE=1
export CHROME_EXECUTABLE=/Applications/Helium.app/Contents/MacOS/Helium

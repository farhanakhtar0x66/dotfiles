Save the following to your persistent global memory / instructions (Claude Code: ~/.claude/CLAUDE.md; Codex: $CODEX_HOME/AGENTS.md), then confirm what you saved and where.

## Clean-home rule (always applies on this Mac)
`~` may contain only the macOS default folders, `~/.config`, `~/.extra` and `~/.zshenv`. Never create files or folders directly in `~`, hidden or not, and don't make tools do so.
- Config → `~/.config/<app>`. Everything else (data, state, caches, toolchains, binaries, downloads) → `~/.extra`: `XDG_DATA_HOME=~/.extra/share`, `XDG_STATE_HOME=~/.extra/state`, `XDG_CACHE_HOME=~/.extra/cache`, `XDG_BIN_HOME=~/.extra/bin` (on PATH). `CARGO_HOME`, `RUSTUP_HOME`, `GRADLE_USER_HOME`, `ANDROID_USER_HOME`, `PUB_CACHE`, `GOPATH`, `BUN_INSTALL`, `CODEX_HOME` all point into `~/.extra`.
- Source of truth: `~/.config/home/env.sh`. Before installing or configuring a tool, find its XDG/relocation variable and add an `export` there.
- Hard-coded `~/.<name>` paths get moved to `~/.extra/home/<name>` with a hidden symlink by a watcher; prefer a variable so no symlink is needed.
- Check with `~/.config/home/tidy -n`.

# Clean-home rule

`~` holds only the macOS folders, `.config` (settings), `.extra` (everything else),
`.zshenv`, Claude's own entries and what macOS owns (`.Trash`, `.CFUserTextEncoding`).

| Path | Variable |
|---|---|
| `~/.extra/share`, `state`, `cache`, `bin` | `XDG_DATA_HOME`, `XDG_STATE_HOME`, `XDG_CACHE_HOME`, `XDG_BIN_HOME` |
| `~/.extra/cargo`, `rustup`, `gradle`, `android`, `codex`, … | per-tool homes (`env.sh`) |
| `~/.extra/home/<name>` | apps that hard-code `~/.<name>` (hidden symlink left in ~) |
| `~/.extra/attic/<date>` | junk swept from ~ (safe to delete) |

- `env.sh` — every relocation variable; read by `~/.zshenv`, pushed into launchd at login.
- `tidy` — moves stray dotfiles into `~/.extra` (`-n` dry run, `--undo` reverts).
- LaunchAgent `com.dotfiles.home-tidy` runs `tidy` whenever ~ changes.
- `ls` hides the symlinks when listing ~ (`command eza -la ~` shows them).

New tool? Add its variable to `env.sh` (and `DEST` in `tidy`) so no symlink is needed.

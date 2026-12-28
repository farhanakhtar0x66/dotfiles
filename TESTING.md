# Test checklist
Open a new Ghostty window first.

## Shell
`exec zsh` · prompt is one line of pills, full path · `echo $XDG_CACHE_HOME` → `~/.extra/cache` · `tidy -n`

## tmux (prefix Ctrl-a)
| Keys | Does |
|---|---|
| `\|` `\` `%` / `-` `_` `"` | split side-by-side / top-bottom |
| `Alt-Enter` · `Alt-w` · `Alt-z` | split right · close pane · zoom (no prefix) |
| `Ctrl-h/j/k/l` | move between panes and nvim splits |
| `c` · `h`/`l` · `Space` | new window · prev/next · last |
| `g` · `b` · `y` · `s` · `r` | lazygit · btop · yazi popups · picker · reload |

## Neovim (leader Space — press and wait for the menu)
| Keys | Does |
|---|---|
| `␣e` | explorer (`/` filter) · `-` oil |
| `␣ff` `␣fs` `␣fb` `␣fr` | files · grep · buffers · recent |
| `Alt-o` / `␣ao` | OpenCode panel (left), in the file's repo with the file attached · `Ctrl-l` back |
| `␣ak` · `␣as` · `␣ax` · `␣aa`/`␣ad` | ask · send selection · prompts · accept/reject edit |
| `gd` `gr` `gI` `K` · `␣ca` `␣cn` `␣cf` | LSP navigation · action, rename, format |
| `]h` `[h` `␣hs` `␣hp` `␣hB` · `␣lg` | git hunks · lazygit |
| `␣r` | compile & run current file |
| `␣pp` `␣pr` `␣pa` | CP: receive problem, run tests, add test (Competitive Companion) |

Check: `:checkhealth vim.lsp opencode`, `:Lazy profile`.

## Bar
`sketchybar --reload`, switch workspaces (`Alt-1`…`Alt-9`), scroll the volume pill.

## Wallpaper
Moon icon in the menu bar → **Choose World…** · open a window over the globe and it pauses · lock (`Ctrl-Cmd-Q`): same
world, colour and pixel size; unlock and it starts turning from that frame (**Match Lock Screen** turns this off).

## OpenCode
`opencode run "what are your rules about comments?"` should quote `opencode/AGENTS.md`.

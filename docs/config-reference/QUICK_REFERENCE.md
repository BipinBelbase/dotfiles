# Mac shortcuts and desktop map

**Open an app** with `Cmd + D` for TenDesks, `Cmd + Return` for Ghostty on 3
or `Cmd + Shift + Return` for Zen on 2. Spaceman is configured
locally. It shows the desktop numbers in the menu bar.

## Where does my app open?

| Space | New windows | Space | New windows |
|---|---|---|---|
| 1 | Finder | 6 | Safari |
| 2 | Zen | 7 | Google Chrome |
| 3 | Ghostty | 8 | Preview, Notion, Books, Office |
| 4 | ChatGPT, Claude, Codex, Ollama | 9 | Mail, Messages, Slack, Teams, Discord |
| 5 | Code, PyCharm, Cursor, Zed, Xcode | 10 (key `0`) | Spotify, Music, TV |

[Full app list and login behavior](yabai/REFERENCE.md#ten-desktops) ·
[All global shortcuts](skhd/REFERENCE.md) · [Recovery](#recovery-when-something-stops-working)

At login, yabai loads placement rules and skhd listens for keys. The rules
do not open apps. A new standard window may briefly appear here before it
moves. You stay on the current Space unless the app or a launcher changes focus.
An existing window stays where you put it.

## Switch desktops or move a window

Use the number row. `0` means desktop 10. Hold all keys in a chord together.

| I want to… | Keys | Example |
|---|---|---|
| Go to a desktop | `Cmd + number` | `Cmd + 3` goes to the terminal desktop |
| Send a window and stay here | `Cmd + Shift + number` | Focus Spotify and press `Cmd + Shift + 0` to send it to 10 |
| Move a window and go with it | `Cmd + Ctrl + number` | `Cmd + Ctrl + 7` moves the window and follows it to 7 |
| Toggle the last two desktops | `Ctrl + Tab` | Go from 3 to 5, then toggle 3 ↔ 5 |
| Move one desktop left or right | `Option + [` or `Option + ]` | From 3, go to 2 or 4 |

With Control and Option swapped in macOS, press the physical **Option** key
with Tab for `Ctrl + Tab`. This global shortcut takes priority over browser tab
cycling. `Cmd + Tab` still switches apps. `Ctrl + [` still enters tmux copy mode.

When you switch Spaces, an already focused window keeps focus. If focus is
missing, yabai tries the first visible standard window on that desktop.
An empty Space has no app window to focus. `Cmd + Space` manually focuses
the first tiled window on the current Space.

If a window seems lost, check the table above. To see actual locations and
suggested moves, run `cd ~/dotfiles && python3 tools/ten_spaces.py`. This
preview leaves your windows and shortcuts alone.

## The core window shortcuts

These are the main i3-style controls. The letters follow the Vim/i3 direction pattern.

| Action | Shortcut |
|---|---|
| Focus left / down / up / right | `Cmd + H/J/K/L` |
| Swap the current window | `Cmd + Shift + H/J/K/L` |
| Toggle floating | `Cmd + Shift + Space` |
| Fill this Space / restore tiled layout | `Option + Shift + F` |
| Minimize to Dock (macOS default) | `Cmd + M` |

`Option + Shift + F` toggles yabai zoom. Use the green window button for native Full Screen (a separate Space). Details: [Yabai reference](yabai/REFERENCE.md#maximize-fullscreen-and-minimize).

Tiles have a 1 px gap and no outer padding. The focused window is fully
opaque. Other eligible windows are 95% opaque. Hold Option and drag with
the left mouse button to move a window or the right button to resize it.

## tmux essentials

- Prefix: `Ctrl + Space`.
- Project picker: `Ctrl + F`.
- Last project session (toggle back): Prefix, then `Tab`.
- Next / previous project session: Prefix, then `n` / `p`.
- Open running sessions only: Prefix, then `d`.
- Choose a session in the tmux tree: Prefix, then `s` or `m`.
- Detach without ending work: Prefix, then Shift+D.
- Close current session with confirmation: Prefix, then `x`.
- Search all configured tool shortcuts: Prefix, then `/` or `?`.
- Activity window inside the project: Prefix, then `1–9`.
- Move between panes: Prefix, then `h/j/k/l`.
- Split panes: Prefix, then `\` or `-`.

Use one session per project; window 1 for code/Neovim, 2 for AI/Codex,
and 3 for run/tests/server (create these as needed). Panes keep processes
visible simultaneously. `n`/`p` navigate sessions, not windows.

## Find a setting or shortcut

Search this page with `Cmd + F` in a browser, or use the terminal shortcut
menu with Prefix / or Prefix ?. The menu reads [the shared index](../../stow/shortcuts.index)
and uses a short, searchable guide for each tool. All repository-declared
keys are distinct from inherited and external app keys. For full detail, follow
the guide links. The files in the last column are the maintained sources.

| Area | Guide or quick example | Configuration |
|---|---|---|
| Global keys | [skhd shortcuts](skhd/REFERENCE.md) | [skhdrc](../../stow/skhd/.config/skhd/skhdrc) |
| Window placement | [yabai rules and layout](yabai/REFERENCE.md) | [yabairc](../../stow/yabai/.config/yabai/yabairc) |
| Terminal sessions | [tmux keys](tmux/REFERENCE.md) | [.tmux.conf](../../stow/tmux/.tmux.conf) |
| Neovim | [Shortcuts and settings](../../stow/nvim/.config/nvim/REFERENCE.md) | [Lua configuration](../../stow/nvim/.config/nvim/lua/) |
| PyCharm with IdeaVim | `Shift + H/L` changes editor tabs | [.ideavimrc](../../stow/ideavim/.ideavimrc) |
| Shell | `lg` opens lazygit, `back` returns to the last folder | [.zshrc](../../stow/zsh/.zshrc) |
| Terminal appearance | Font, theme and padding | [Ghostty config](../../stow/ghostty/.config/ghostty/config) |

For Python, Git, FastAPI, Docker and AI/ML command examples, use `ff --keys uv`
(or any search term). See the [engineering workflow](ENGINEERING_WORKFLOW.md).

## Recovery when something stops working

1. Run `yabaireload` in Zsh and choose **1** for status. If only Ghostty fails,
   check its Secure Keyboard Entry lock.
2. Test `Cmd + 2`, then `Cmd + 3`. A responsive socket alone cannot confirm switching.
3. If you intend to restart **both** services, use `Cmd + Shift + R` or
   `yabaireload` option **2**. The global key can override browser hard refresh.
4. For a failed switch, duplicate login agent or macOS upgrade, use the
   [troubleshooting runbook](../YABAI_TROUBLESHOOTING.md). For a repeatable
   check, see the [live desktop test](yabai/REFERENCE.md#repeat-the-live-space-test).

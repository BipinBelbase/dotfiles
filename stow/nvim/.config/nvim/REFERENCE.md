# My Neovim reference

Start here when you forget a shortcut. This package is **LazyVim with your personal overrides**, installed from `~/dotfiles/stow/nvim/.config/nvim` at `~/.config/nvim`.

Reviewed against Neovim 0.12.5 and the locally installed LazyVim revision `99970099` on 2026-09-24. The older Neovim folders elsewhere in this repository are not this configuration.

## Find the right page

| Page | What you will find |
| --- | --- |
| [My custom shortcuts](docs/reference-custom.md) | Your changes first: save, clipboard, scrolling, Harpoon, completion, running, terminals and uppercase-D debugging |
| [Inherited shortcuts and plugin controls](docs/reference-defaults.md) | LazyVim defaults, ordinary Vim editing, file search, LSP, Git, refactoring, explorer, database and undo controls |
| [My settings and known surprises](docs/reference-settings.md) | Every active customization by config file, enabled/disabled features, conflicting bindings and limitations |
| [Complete mapping inventory](docs/reference-keymap-inventory.md) | Searchable snapshot of registered mappings, plugin declarations and language-dependent keys |
| [Python and C debugging walkthrough](docs/debugging.md) | Existing step-by-step debugging exercises |
| [All tools](../../../../docs/config-reference/QUICK_REFERENCE.md) | Yabai, skhd, tmux and Neovim index |

## How to read the keys

- **Space** is your leader key. `Space f f` means press Space, release it, then type lowercase f twice.
- **Ctrl+k** means hold Ctrl and press k. **Cmd** is the macOS Command key; **Alt** is Option.
- Uppercase matters: `Space D b` requires **Shift+d**, then lowercase b. It is different from `Space d b`.
- **Normal**: press Escape before using the shortcut. **Insert**: typing text. **Visual**: text selected with `v`, `V` or Ctrl+v.
- A key inside an explorer, search popup or terminal can have a different meaning from the same key in a code buffer.
- **Built-in** means Neovim itself; **inherited** means LazyVim or an enabled plugin; **custom** means your own config changes it.

## The small daily set

| I want to… | Keys | Origin |
| --- | --- | --- |
| Find a project file | `Space f f` | Inherited; reliable alternative to Space Space |
| Search text across the project | `Space /` | Inherited |
| Browse folders | `Space e` | Custom Snacks Explorer |
| Find a file anywhere under home | `Space f F` | Custom |
| Save / name a new file | `Space f s` | Custom |
| Pin my current file | `Space h a` | Custom Harpoon |
| Jump to a pinned file | `Space 1` through `Space 5` | Custom Harpoon |
| See documentation / go to definition | `K` / `g d` | Inherited; needs an attached language server |
| Rename a code symbol | `Space c r` | Inherited; needs language-server support |
| Format | `Space c f` | Inherited |
| Accept a completion suggestion | `Ctrl+y` in Insert mode | Custom; select a suggestion first with Ctrl+n |
| Switch project session | `Ctrl+f` inside tmux | tmux normally intercepts it; Neovim also has a Normal-mode mapping |
| Search forgotten keybindings | `Space s k` | Inherited |

## A normal coding session

1. In tmux, press **Ctrl+f**, choose the project folder, then open Neovim there. The picker creates or reuses a named session; you do not have to type `cd` first. See the [tmux project workflow](../../../../docs/config-reference/tmux/REFERENCE.md).
2. Use **Space f f** to open a file and **Space h a** to pin it. Use **Space 1–5** for files you revisit often.
3. Use **Space /** for project text, **gd** for a definition, and **Ctrl+o** to return.
4. Edit, use **Space c f** to format, then **Space f s** to save.
5. For a small supported file, **Space r r** saves and runs it. Python uses `uv run` in a project with `uv.lock`, then the nearest `.venv`, then `python3`. Pyright reads the same `.venv`, so packages installed there are not marked as missing; `Space c v` picks another environment. Press Ctrl+\ then Ctrl+n to leave Terminal mode, then q to close the runner float (after checking the output). For an actual project, run its normal test/build command in a tmux pane or terminal.
6. Use **Space D b**, then **Space D c** when you need a breakpoint and debugger.

## Check changes side by side

After Claude, Codex or you change files, press **Space g d**. Git's version is on the left and your file on the right. It works for any tool because it only compares files.

| Key | Action |
| --- | --- |
| **y** / **n** | Keep this change / put the old lines back, then jump to the next. Select lines with **V** first to answer for only those. |
| **i** | Edit the new side. Press **y** afterwards to keep your version. |
| **u** | Undo your last answer or typing in this file |
| **q** / **Q** | Save and go to the next file / save and stop |

A file closes once every change has an answer, and the next one opens. **Space g g**, then **Ctrl+t** opens the same view for one file in Lazygit. Old means the last staged or committed version, so commit before asking an AI for changes. Nothing is staged for you. Unanswered changes stay in the file and show again next time. So do changes you kept, until you stage or commit them. New and deleted files do not appear here, so check those in Lazygit.

## On-demand AI

Type normally for the same Blink list. AI stays idle until you ask. With Neovim 0.12, open a saved file and press **Space a** for the existing rounded Which-Key list.

| Action | Keys |
| --- | --- |
| Choose your signed-in CLI | **Space a s** shows the current choice. Select `codex` or `claude`. Switching sends nothing. |
| Learn | Select a function with **V** or leave the whole file in scope. **Space a e** → **Explain only** → ask “How is this dependency resolved?” Check the provider and scope before confirming. **q** closes the answer. |
| Refactor | **Space a e** → **Plan refactor**. Read the structure and risks. **q** cancels. **Space a e** in the plan requests a replacement after a second confirmation. |
| Review one change | Read `-` old and `+` new lines. **Space a j/k** moves forward/back, **Space a y/n** accepts/rejects just that hunk. **Space a x** or **q** drops the rest. Accepted lines stay unsaved. Use **u** to undo or **Space f s** to save. |
| Chat or work on the project | **Space a i** toggles project chat. **Space a a** is an alias for the same session. The title shows the file open in Neovim. Chat can read and edit project files with provider permission prompts. **Space a c** opens a coding terminal in a clean Git worktree. The agent can write before review. |
| Move chat | **Esc Esc**, then **Space a w** reopens the chat in its other layout, rounded float or right split. Each chat remembers its layout when hidden. Below 100 columns it reopens floating. |
| Hide, resume or stop | **Esc Esc** hides a chat or agent while you type. One **Esc** still goes to the CLI. Repeat the shortcut in that project with that provider to resume. After switching providers, **Space a c** offers to resume or stop an existing agent. Stopping it leaves the new agent unopened. To stop the local job, press **Ctrl+\\** then **Ctrl+n**, then **Space a x**. In a pending ask, **Space a x** or **q** cancels it. |
| Inspect project changes | **Space a r** shows status and the tracked diff from the first clean agent start in this Neovim session. **q** closes. Use **Space g g** for normal Git work. |

Type the question in the rounded prompt. **Enter** continues to confirmation. **Esc** or **Ctrl+c** cancels. The prompt bypasses shared input history. Native CLI sessions may keep their own records.

**Check before sending.** Visual mode limits replacements to whole selected lines. Both requests share the entire current buffer including unsaved text. Only confirm for a trusted project without sensitive text, extra billing, configured hooks or MCP servers. Review [the provider checks and limitations](../../../../docs/config-reference/AI_WORKFLOW.md) first. On a failure check the native CLI in **Space t t** or pick the other provider and ask again. The Neovim helper never resends or forwards a conversation. Hiding the terminal leaves the CLI running.

## Remember the three layers

| What you are controlling | Keys |
| --- | --- |
| macOS application windows | `Cmd+h/j/k/l` |
| tmux panes | `Ctrl+Space`, release, then lowercase `h/j/k/l` |
| Neovim splits | `Ctrl+w`, then `h/j/k/l` |
| Neovim files | `Space f f`, `Space ,`, or `Space 1–5` |

Your custom **Ctrl+k opens signature help**, so use **Ctrl+w k** to focus the upper Neovim split. macOS/skhd uses **Option+Shift+f** for window zoom. Use `/` or **Space /** to search in Neovim.

## When a shortcut seems different

Your replace, recent-file and disabled Space Space shortcuts stay consistent after Telescope loads. **Space r s** opens refactoring; **Space r l** is your live-server command. See [Known surprises](docs/reference-settings.md#known-surprises) for the decisions behind these mappings.

For current live help, press **Space s k** and search an action name, or **Space ?** for buffer mappings. To see who defined one particular shortcut, enter `:verbose nmap <leader>fr`. Use `:verbose imap <C-y>` for Insert mode, or `:verbose xmap <leader>rs` for Visual mode.

This reference documents config-defined mappings, relevant inherited mappings and common built-in editing keys. Plugin panels and language servers can add buffer-local keys when opened or attached; their local help and the live mapping search remain authoritative after updates.

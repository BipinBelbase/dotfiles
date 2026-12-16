# Neovim standalone preview

This profile ports the Neovim setup in BipinBelbase/dotfiles at commit
`7a1f65cd28e56cd5036b0ed01da291f0585ba3ed`. It uses Neovim's built-in package
manager with all 45 enabled editing plugins pinned to the original commits.

## Try it in a browser

Open a [blank GitHub Codespace](https://github.com/codespaces) and paste these
commands into its browser terminal.

```sh
git clone --depth 1 --single-branch --branch nvim-standalone-v2 https://github.com/BipinBelbase/dotfiles.git dotfiles-v2
cd dotfiles-v2
bash stow/nvim/.config/nvim/try_codespace.sh
```

The launcher gives Neovim 0.12.5 its own temporary config, plugins and sample
project. Press `Space e` to open Snacks Explorer and `Space f f` to find
`demo.py`. Use `main` for the existing LazyVim version of the dotfiles.

## Try it on macOS

Use Neovim 0.12.5, the version used for the comparison. Move the extracted
`nvim-standalone-preview` folder to `~/.config/` or your `XDG_CONFIG_HOME`.
Start it from a project in Ghostty.

```sh
NVIM_APPNAME=nvim-standalone-preview nvim
```

After the plugins install, check the actual revisions and personal Lua files
in both local profiles. This command reads the files and Git revisions.

```sh
python3 "${XDG_CONFIG_HOME:-$HOME/.config}/nvim-standalone-preview/verify_pins.py"
```

The first launch downloads the pinned plugins and builds Telescope's native
fuzzy finder. The profile uses its own plugin data, Mason tools and history.
Launch `nvim` as usual to use your current editor. The preview's different
data directory means tools may take time to install before language features
are ready.

## Configuration

- `init.lua` loads editor options, packages and the startup handlers.
- `lua/config/options.lua`, `keymaps.lua` and `autocmds.lua` are your
  personal settings.
- `lua/plugins/` is your existing set of per-plugin overrides.
- `lua/config/plugin_pins.lua` lists the active plugins, pins and settings
  sources. `nvim-pack-lock.json` records the installed revisions.
- `lua/config/defaults/` holds the ported configuration for the enabled
  plugins and the editor defaults that the original setup supplied.

## What was checked

Both profiles were opened in an embedded Neovim 0.12.5 UI on Linux. The
dashboard header, TokyoNight highlights and Lualine options matched.
The preview matched all 432 captured editing mapping definitions at startup.
In both profiles, `Space e` toggled Snacks Explorer, `Space ff` found and
opened a file, and `Ctrl+n` then `Ctrl+y` inserted a Blink completion.

Pyright and Ruff attached to the Python test file, and Pyright returned
the function signature. `Space j` and `Space k` navigated test diagnostics.
`Space cf` formatted Lua via StyLua. A real debugpy session stopped at the
breakpoint set with `Space Db` and completed after continuing. Harpoon,
the floating terminal, Undotree and `:DBUI` worked in both profiles. All
45 enabled editing plugins loaded. A clean install built Telescope's
native fuzzy finder.

The old Lazy management actions and the LazyVim changelog entry were
removed. The follow-up audit fixed the loader's handling of the
Vimscript-only Dadbod UI plugin, and restored the original profile's
deprecation-warning preference. Try Ghostty rendering, macOS shortcuts
and your normal project tools before making the preview the default.

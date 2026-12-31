# Find a command and get back to work

One searchable reference, not another shell framework. On Mac and Linux:

- Ctrl+F opens a project; Ctrl+P shows pins in that picker, Ctrl+G pins or unpins.
- Ctrl+R finds a command previously run in your shell. Review it before executing.
- `ff --keys uv` searches the existing read-only shortcut guide, including example commands you haven't used yet. Replace `uv` with `pytest`, `FastAPI`, `MPS`, `Docker`, `git`, etc.
- Inside tmux, Ctrl+Space then `/`, then `/` again searches all categories. Or select **engineering commands** to browse. Enter closes the guide, not runs the displayed command.
- On Mac, the separate `help` alias still opens navi when installed. No change to that tool.

The [command reference](../../stow/engineering-commands.txt) is the single source for these examples. To add one, edit a line in the form `command | meaning and prerequisites |` (three columns, the last is empty because examples are not keybindings). Do not put API keys, credentials, machine-local paths or private data in it. Prefer the actual project README over a generic example when they differ. No new alias, dependency, installation, or automatic execution.

## Python and uv, in plain English

`uv` manages the project's Python environment and dependencies. A new project can start with `uv init my-project`; for an existing uv project, `uv sync --locked` restores dependencies from an up-to-date lockfile. `uv add requests` intentionally adds a dependency, and `uv run python main.py` runs the script in the project environment without needing to activate it manually. `uv run pytest -q` runs tests if pytest is a declared dependency. `uv run` can create or sync the environment; it is not a read-only operation. Do not convert existing projects to uv just for consistency.

- `pyproject.toml`: the intended dependencies and settings.
- `uv.lock`: resolved versions; normally commit it for applications.
- `.venv/`: local environment; do not commit it.
- `.python-version`: optional pinned Python version.

## Each project owns its actual commands

Add this small section to the project's existing README (not a new global alias). Examples, not obligatory filenames:

```md
## Run locally
- Setup: uv sync --locked
- Run: uv run python main.py
- Test: uv run pytest -q
```

FastAPI projects might use `uv run fastapi dev main.py` (development only; use the actual entry point). AI/ML projects might use `uv run python experiment.py` (use the actual experiment and arguments). Record seed, dataset version, model/checkpoint and output directory in the experiment's own notes; add only when meaningful. Store secrets, large data and checkpoints outside Git. For Apple Silicon PyTorch projects, the guide includes the MPS availability check; availability does not mean every operation supports MPS. Projects using another package manager should keep their existing commands.

## Resume after a break

Use the project's existing handoff or a small NEXT.md, not another task manager. Example:

```md
Branch: feature/bigram
Last verified: uv run pytest -q
Next: measure held-out loss for the bigram baseline
```

Keep this current only when interrupting meaningful work. Save your editor buffers and detach tmux with Ctrl+Space then Shift+D. A restart ends live processes; the note tells you how to resume, not restores memory. Use window 1 for code, 2 for AI/Codex, 3 for run/tests/server if useful. No need to create all three automatically.

References: [uv projects](https://docs.astral.sh/uv/guides/projects/), [lock and sync](https://docs.astral.sh/uv/concepts/projects/sync/), [FastAPI first steps](https://fastapi.tiangolo.com/tutorial/first-steps/), [PyTorch MPS](https://docs.pytorch.org/docs/stable/notes/mps.html), [Docker Compose](https://docs.docker.com/reference/cli/docker/compose/).

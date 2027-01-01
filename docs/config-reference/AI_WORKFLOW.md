# On-demand AI coding in Neovim

**Available and opt-in.** The [key guide](../../stow/nvim/.config/nvim/REFERENCE.md#on-demand-ai) describes the implemented native CLI fallback. The original proposal below records the trial criteria. It has no CodeCompanion dependency, ACP package, installer change or new completion source.

## Trial result

In an isolated Neovim 0.12.7 session, CodeCompanion [v20.7.0](https://github.com/olimorris/codecompanion.nvim/tree/c3b0ce282c6610a496fd726b3315cdbef1d50287) ran with its mock ACP connection. An explain-only request allowed a mock agent to change the temporary copy. The plugin dropped out-of-range edits but put the selected edits into the source buffer before review. Rejection restored unsaved lines. Its [inline permission handler](https://github.com/olimorris/codecompanion.nvim/blob/v20.7.0/lua/codecompanion/interactions/inline/adapters/acp.lua#L235-L255) granted mock read, search and fetch requests automatically. The trial stopped there. The tagged [Codex adapter](https://github.com/olimorris/codecompanion.nvim/blob/v20.7.0/lua/codecompanion/adapters/acp/codex.lua) also defaults to API-key auth. The [Claude adapter's trust warning](https://github.com/agentclientprotocol/claude-agent-acp#trusted-folders) rules it out for this setup.

## Before using it

- Use a separate checkout and a disposable worktree. Keep the live dotfiles checkout on main. Use the existing signed-in CLIs and [shared instructions](../../stow/ai/rules.md). Project instructions take precedence. No setup script, plugin sync, adapter or new key is required by these changes.
- Check the account, subscription limits, overage settings, installed flags and effective project rules yourself. Cancel if a credential helper, API billing, automatic permissions, hooks or MCP servers are active or uncertain. Native settings and managed policies vary. The helper cannot audit them or guarantee a provider's billing. A login check verifies a method, never the remaining allowance. The CLI may still read its own instructions and retain local data.
- **Questions and history.** The rounded file prompt uses a disposable buffer with swap and persistent undo off. It bypasses Snacks input history even on cancel. Ordinary input history, including any older entries, stays intact. Neovim stores the provider name under `stdpath("state")/ai-provider`. Native CLI histories and provider retention are separate.
- **Switching.** Use **Space a s**, then **Space a i** (alias **Space a a**) for project chat or **Space a c** for a coding agent. Chat can read and edit project files. Both providers retain their normal permission prompts. No conversation is forwarded. After a limit or failed request, check the native CLI and send a new prompt yourself. The helper refuses custom CLI homes and uses a small environment allowlist.
- **Side chat.** Open chat with **Space a i** or **Space a a**. **Esc Esc** hides it, keeping its layout and process. **Space a w** then reopens the same running chat in its other layout, the default float or a right split (100 columns minimum). Double Esc never reaches the CLI, so its own double-Esc action is unavailable here. To stop the chat, press **Ctrl+\\**, then **Ctrl+n** for Normal mode, then **Space a x**.
- **Codex.** The [CLI](https://developers.openai.com/codex/cli/reference/) must report ChatGPT through `codex login status`. File requests need a Git worktree. They use ephemeral `exec` with user config ignored and the same automatic [credential store](https://developers.openai.com/codex/auth/#credential-storage) selection for both the check and request. Check your account if file and Keychain logins differ. Interactive sessions use the normal store and require an empty `mcp list --json` result. Chat uses workspace write access and on-request approvals, with hooks, plugins, apps, web search and multi-agent features disabled. Selected-code requests remain read-only. Unsupported flags can prevent launch. Check managed policies and project instructions separately.
- **Claude Code.** The helper requires a recognizable stable version from 2.1.290 onward and a `claude.ai` [login status](https://code.claude.com/docs/en/cli-reference). This floor covers [usage-limit continuation and idle compaction](https://code.claude.com/docs/en/settings-reference), which it turns off along with background summaries. Restricted modes disable built-in tools and [automatic @file expansion](https://code.claude.com/docs/en/env-vars). File requests use personal print mode with CLI session persistence off. The launcher requests strict MCP selection and disables hooks. Loading user settings alone may omit scoped project rules. If a required rule is missing, cancel and use the native CLI directly.
- Only approve files safe to share in full. Git ignore patterns and some common sensitive filenames are blocked. This is not a secret scanner. A proposal must parse as an array of lines. Invalid output, a changed buffer or a provider switch cancels application. There is no accept-all action. Stopping discards pending output and signals the local process group. A process that detaches into another group or remote work may survive. Nothing can retract data already sent.
- Chats are separate per real root and provider. One coding agent can hold a worktree at a time across providers and Neovim instances sharing the same state directory. After switching, **Space a c** offers Cancel, Resume or Stop. Stop first, then ask again to launch a different agent. The empty `ai-agent-*.lock` marker is released on normal exit. A crash can leave a stale marker. Check the reported path and confirm the old agent has stopped before removing only that marker. Use a fresh, clean worktree for project edits. Review covers on-disk changes since the first clean HEAD in this editor session, including any unrelated edits since then. It lists untracked names, omits ignored files and leaves nested submodule changes for separate review. Open another worktree separately. Restarting Neovim loses the in-memory baseline. The helper never stages, commits, pushes or rolls anything back.

## Checks before integration

Run `tests/run.sh --filter 'Neovim on-demand'` with Neovim 0.12 and Git, then `tests/run.sh`. The focused case uses disposable projects and fake CLI executables. The Mac gate still requires physical key, login, permission, cancellation, UI and timing checks on each installed provider. For the Harpoon and Blink regressions, set `NVIM_TEST_PLUGINS` to a directory containing the pinned plugin checkouts before running the suite. Verify Ctrl+n with the language server attaching both before and after first entering Insert mode.

## Original proposal

Original status at `c14b895`: **plan only, no runtime changes**. Audited base: `a44696ddface3557979a3cf4b27954a49e315ec0` (main). Branch: `herbie/ai-workflow`. Recheck main and the final Mac verification before integration. Do not switch the live symlinked checkout.

### Goal

Keep the current fast, manually controlled terminal/editor workflow. Add one optional AI interface for asking, editing selected code, working on whole projects and reviewing changes, with both existing Codex and Claude CLI subscriptions. AI must never start, suggest, send, index or edit code solely because the editor opens or the user types. Prefer the smallest implementation with clear, visible controls. No additional paid API, new launcher, duplicate picker, assistant-specific completion engine, or speculative productivity tuning.

### Existing behavior: preserve exactly

The current [editor spec](../../stow/nvim/.config/nvim/lua/plugins/editor.lua) uses Blink with preset `none`, `ghost_text.enabled=false`, `preselect=false`, `auto_insert=false`, `documentation.auto_show=false`, rounded opaque completion/documentation/signature windows and label/description plus kind icon/kind columns. Ctrl+n/p selects, Ctrl+y accepts, Ctrl+e cancels and Ctrl+Space has no Blink action. This is ordinary language-server/path/snippet/buffer completion, not AI. Do not add an AI source or modify these settings (including inherited command-line behavior). Ctrl+k in Normal toggles signature help; Ctrl+y in Normal redoes. Preserve insert, visual, normal, terminal and command-line behavior.

Keep all existing mappings and appearance: `Space f f`, `Space /`, `Space s k`, `Space ?`, Harpoon, `Space r r`, `Space r s`, `Space t t`, mini.diff / Git, LazyGit, clipboard, normal refactoring and diagnostics. Keep `gr` (references), native `ga`, ordinary y/n/q/u and tmux/Zsh/Ghostty keys. Keep existing colors, Which-Key, floating-window borders, no sidebar by default. Do not reopen unrelated IdeaVim, Harpoon or desktop work. See the [current Neovim guide](../../stow/nvim/.config/nvim/REFERENCE.md) and [mapping inventory](../../stow/nvim/.config/nvim/docs/reference-keymap-inventory.md). Dated reference snapshots are not a substitute for live maps.

### Intended actions and appearance

Press Space then a and use the existing compact rounded Which-Key list (not a second launcher):

```
╭─ AI ─────────────────────╮
│ e  Ask / edit selection  │
│ a  Toggle chat           │
│ c  Toggle coding agent   │
│ s  Switch provider       │
│ r  Review changes        │
╰──────────────────────────╯
```

- **Space a e** (Normal / Visual): prompt with the chosen provider shown. With a selection, edits are limited to the selected lines (the rest of the buffer is context). No selection: explicitly identify the current file scope. Example: select a FastAPI function and ask “Explain how the dependency is resolved; do not edit.” The explanation appears in a rounded float; q closes that float. For an edit, “Propose a refactor that preserves behavior”; follow existing agent rules, show structure and risks, obtain yes before refactor. A proposed diff is reviewed before saving. Show old/new code, provider, hunk position and accept/reject labels.
- **Space a a**: show/hide an explicit AI chat, no auto-submit. Closing/hiding UI must not be confused with canceling.
- **Space a c**: show/hide the selected provider's native CLI terminal for whole-project investigation and coding. Reopen the same project/provider session where supported. Do not change the existing Space t t shell. Native provider approvals remain active.
- **Space a s**: choose Codex or Claude using one existing picker/UI convention. Show current choice. Save only a nonsecret provider preference under local state, not credentials or chat transcripts in Git. A quota error is not permission to contact another provider automatically; user selects the next provider and explicitly sends context. No cross-provider conversation-history transfer is promised. Use a brief existing project NEXT.md/handoff or explicit summary of task, current Git diff, changed files, tests, next action.
- **Space a r**: inspect project changes against a recorded clean starting point using the existing Git review workflow or the pinned plugin's review UI if verified. Full-project agents may write files before review; never represent that as a pre-write approval. For risky or multi-file work, use an isolated worktree. Never stage, commit, push, deploy or destroy files automatically.
- **Review only:** `Space a y` accept current proposed hunk, `Space a n` reject, with an explicit next/previous hunk and stop action shown in review help. Plain y/n may be used only inside a dedicated review popup if supported, never in normal code buffers. Do not install the plugin defaults `ga` / `gr` globally or replace LSP references; disable automatic accept-future/all modes. Preserve normal undo and avoid overwriting user changes while a response is pending. Reject all restores the exact pre-request buffer (including unsaved edits); accept does not auto-save. Normal keys remain functional on other buffers and after review. Use a review-scoped cancellation action; q closes only appropriate AI-owned UI, never replaces normal macro recording.

These are candidate bindings, not already implemented. Check all modes and available filetypes for conflicts before adding anything; an existing mapping wins. Match the existing rounded, opaque style without changing the global theme. Do not alter existing completion boxes.

### Technical choice and constraints

Use [CodeCompanion.nvim v20.7.0](https://github.com/olimorris/codecompanion.nvim/releases/tag/v20.7.0) as a single pinned trial, requiring Neovim 0.12. [Tagged inline behavior](https://github.com/olimorris/codecompanion.nvim/blob/v20.7.0/doc/usage/inline.md) supports ACP Codex and Claude, visual selection, temporary ACP buffer copy and diff; actual behavior must be tested. It brings edits back into a buffer for review; do not claim an untouched original buffer or transactional approval if the runtime does otherwise. Reject/save/undo semantics and selection boundaries are release acceptance gates. If required safeguards cannot be met without a large custom wrapper, keep native CLI + existing Git tools and stop the plugin trial.

Use native Codex and Claude CLIs for project work; ACP inline/chat for each only after confirming the actual installed CLI, compatible adapter, legitimate subscription-based authentication and permissions. See [canonical Codex ACP](https://github.com/agentclientprotocol/codex-acp) and [authentication](https://github.com/agentclientprotocol/codex-acp/blob/main/docs/authentication.md); do not use archived adapter packages. Verify the supported Claude adapter/auth method directly, not credential copying or subscription workarounds. If provider is missing, incompatible, at limit or requires separate API billing, explain and offer native CLI or manual selection; do not install, login, buy, silently switch or pass an API key. Gemini is an optional future choice only if genuinely needed, not part of this branch.

Use the existing [shared AI rules](../../stow/ai/rules.md) linked to Codex and Claude, with project rules taking precedence. Do not duplicate rules or overwrite personal configurations. No blanket trust, `--yolo`, automatic MCP/hook execution, implicit clipboard inclusion or automatic network requests. AI context is sent only by a deliberate prompt; warn for sensitive buffers and do not include unrelated files/secrets/ignored data. Native agents may request more context and tool actions; keep normal prompts and sandbox/permission settings.

### Implementation steps and boundary

1. Verify the source base and read AGENTS.md, CONTRIBUTING.md, Neovim reference, keymaps, editor/UI/LSP specs, lockfile, shared AI rules, package and link inventory. Read pinned plugin source rather than assume the latest docs match. Record exact installed versions. Check current main and branch diffs; do not discard anyone's work. Use an independent clone/worktree with temporary HOME, XDG config/data/state/cache and private tmux socket. Never change the live links, packages, sessions or backups. No CI requests or merge until authorized.
2. Capture a baseline of existing mappings (including Normal/Insert/Visual/operator/terminal/command-line and LSP-local), Blink merged options, Which-Key style and startup. Use available tested dependencies; if missing, record blocked instead of touching live packages. Run relevant existing tests on the same isolated environment before modifications.
3. Add one human-readable `stow/nvim/.config/nvim/lua/plugins/ai.lua` plugin spec, pin the verified compatible release/lock. Lazy-load on explicit keys/commands; no eager startup hook. Disable/inhibit default global mappings before the plugin loads, set only explicit controls, buffer-local review mappings and state transitions. Avoid editing existing UI/editor/keymaps unless a specific minimal change is justified and documented. If the pinned API needs a small helper, place it in one named module, not a framework. A missing dependency should not break ordinary Neovim.
4. Bind the provider picker, root-aware native sessions and explicit inline/chat paths. Resolve project root from the buffer's real path (Git root where applicable) rather than `getcwd()` alone because `autochdir=true`. Store per-project/provider session identity and isolate other projects, do not forward prompts unread. Native CLI in terminal outside Neovim remains `codex` or `claude`.
5. Add existing shortcut-catalog entries and one concise user help section in the Neovim reference; demonstrate normal editing, choose provider, explain, review/reject, resume, stop, and recover. No new search engine. Document any required package installation separately for approval, optional/manual availability, no installer rerun.
6. Add focused regression tests, run baseline and candidate under comparable conditions, then test full suite. Report passed/failed/skipped and why; baseline failures do not become passes. Real Mac trial (physical keyboard, installed authentication, UI and timings) is a separate gate. Report exact files and change reasons. Push only to this candidate branch; no push to main, no merge/deletion, no package purchase/installation or live changes. A plan-only commit requires no runtime test claim.

### Acceptance checklist

| Test | Required result |
|---|---|
| Start Neovim and type without using AI | No agent process, network request or AI suggestion; Blink UI unchanged, startup benchmark shows no material slowdown compared with baseline |
| Completion list before/after opening AI | Same border, labels/icons, no preselect/auto-insert/ghost text; Ctrl+n/p/y/e, Ctrl+k, Ctrl+Space and Tab/Enter behavior unchanged |
| Map inventory before/after startup, loading AI, pending and closed | Existing keys and LSP mappings intact outside their explicit context; Space a namespace discoverable, no lost gr/ga/y/n/q/u |
| Ask a question about selected code | Read-only explanation, no file write; float closes predictably |
| Edit two selected lines with unsaved surrounding changes | Proposed changes limited to selected whole lines; reject restores exact unsaved buffer; accept only chosen hunk, no auto-save; undo works; no stale response applied after user changes buffer |
| Cancel, hide, reopen | Explicit stop cancels pending work; hide does not falsely claim stopped; reopening correct session, no runaway duplicate agent |
| Switch provider while one is limited/unavailable | Visible choice, explicit fresh request only; no accidental API billing or transfer of hidden chats |
| Two projects with nested directories and autochdir | Correct root/file context and separate agent state, no changes outside authorized project |
| Project review | Initial snapshot preserved; unrelated/untracked user work preserved; review shows changed files and diff; ignored files/submodules/worktree limitations explicitly reported |
| Missing CLI/adapter/auth, provider offline | Helpful message and normal editing still works; zero silent installs, credential migration or new billing |
| Existing workflow smoke tests | Harpoon, Space rr, normal refactor, Git diff, Which-Key, shortcut search, Ctrl+F/R and tmux still behave like baseline |
| Real Mac | Test with disposable config/worktree and authorized local providers. Actual keyboard/UI, cancellation, permissions, no auto-activity, startup and per-provider results. Mark untested if Mac unavailable. |

### Decision

Use it only if it saves a real context switch or makes reviews safer than opening the native CLI in tmux. Remove the candidate plugin if it fails that bar. Existing workflow is the fallback; there is no requirement to adopt AI while learning or to use it for every task.

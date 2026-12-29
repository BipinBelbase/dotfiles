# Project finder: design decisions

Reviewed 2026-12-29. This document explains why the existing sessionizer is
being extended rather than replaced. See [the current key reference](REFERENCE.md)
for actual commands and the verification checklist.

## Matching and ranking

There are three different jobs: discover candidates, rank them for the query,
and safely open the selected target. Keep those jobs separate.

- The current block view immediately shows open tmux sessions. A blank search
  benefits from that order; for a nonempty query the match must still be relevant.
- Keep fzf's native extended matching and path scoring. Its V2 matcher evaluates
  candidate alignments using a dynamic-programming scoring model; word boundaries
  and contiguous matches contribute to the score. The faster V1 approximation
  trades away some match quality. Switching algorithms or writing another
  matcher is not justified without a measured bottleneck.
- Use the last path component as a tie-break when the installed fzf supports it.
  Use input order for remaining ties. Zoxide already captures frequency and
  recency, so another history database is unnecessary.
- A directory containing a literal `.git` directory or file is a useful project
  signal, including Git worktrees. Do not execute Git once for every candidate
  or make a weak match outrank the requested name just because it is a repository.
  The shallow scan emits markers up to depth three (roots up to depth two);
  deeper projects remain searchable without a special priority.
- Pinning is explicit and a separate view. It must not change normal search ranking.

Space-separated terms are native fzf syntax: try `x y m` for
`xxx-yyy-mmm` and `x y a` for `xxx_yyy_aaa` or a name with spaces.
Each term must match, but separate terms are not a strict ordered phrase.
Use `api$` to match an ending or `^prefix` to match a prefix. Fzf fuzzy
matching is subsequence matching, not arbitrary edit-distance typo correction.

## Separate modes, one familiar entry point

Keep Ctrl+F and Prefix+f. The fast block view stays the default; the
existing search flow remains useful even on a machine without newer fzf.
A pins-only view remembers explicitly selected project paths independently
of whether a session is open. Save local state outside this repository.
File search is opt-in so opening the project picker never starts a recursive
file crawl. Use a bounded project scope, first-party Git file information
where practical, and respect dependency/cache exclusions. Open a selected
file in Neovim without typing its path into an arbitrary running pane.
If a path disappeared, fail clearly and refresh rather than opening the
wrong file or silently creating a replacement.

The user already knows Neovim, tmux and fzf. Keep the key guide discoverable
without replacing the native prefix key or adding a long-lived helper process.
Use [the guide on demand](PREFIX_HINTS.md); the original status bar stays
unchanged and no timer or automatic hint is needed. A real GUI/key timing
trial is required before merging.

## What we learned from upstream projects

| Source | Useful idea | Apply here |
|---|---|---|
| [fzf README](https://github.com/junegunn/fzf/blob/master/README.md) and [matcher implementation](https://github.com/junegunn/fzf/blob/master/src/algo/algo.go) | Extended query terms, path scoring, mature fuzzy matching | Keep the existing engine and optional feature detection. |
| [zoxide algorithm](https://github.com/ajeetdsouza/zoxide/wiki/Algorithm) | Frequency and recency weighting | Preserve history order and skip missing paths; no duplicate history service. |
| [fd README](https://github.com/sharkdp/fd/blob/master/README.md) | Fast file discovery and ignore rules | Learn from its ignore behavior. Do not replace the working project scan or require a new package. |
| [sesh](https://github.com/joshmedeski/sesh) | Bring existing sessions and known directories together | Keep reuse-by-directory, a simple candidate stream and clear mode boundaries. |
| [tmux-sessionizer](https://github.com/ThePrimeagen/tmux-sessionizer) | Fast project switching and bounded roots | Keep the established session naming and avoid global file scanning by default. |
| [Harpoon](https://github.com/ThePrimeagen/harpoon/blob/master/README.md) | A small manually maintained list of frequently revisited items | Persistent project bookmarks, isolated from ordinary ranking. |
| [Snacks picker defaults](https://github.com/folke/snacks.nvim/blob/main/lua/snacks/picker/config/defaults.lua) | Filename bonus, optional frecency, independent candidate sources | Rank names sensibly; reject unmeasured, expensive scoring additions. |
| [tmux formats](https://github.com/tmux/tmux/wiki/Formats) | Built-in client and status state | Keep the normal status format; no prefix-intercepting process. |

## Acceptance and boundaries

Re-run the previous regression suite unchanged. Independently verify
empty and large candidate sets, same-name folders, punctuation/space queries,
excluded directories, renamed sessions, cancellation, rapid typing followed
by Enter, and safe file opening and pin changes. Measure before optimizing:
the previous benchmark's 28,441-directory synthetic workload rejected two
slower scanning alternatives. For the new shallow Git-root boost, five
alternating warm Linux scans returned 27,281 distinct paths with medians
of 225 ms (previous) and 242 ms (candidate). The roughly 17 ms additional
scan time is the measured trade-off for Git-root ordering in that fixture,
not a Mac measurement. No performance improvement is claimed.

No installation, live symlink changes, restart, merge, or extra CI run is
part of this candidate. No project is permanently deleted by a pin removal.


## Final cloud review and Mac handoff (2026-12-30)

The review at 01:00 reproduced two boundary cases before fixing them:
a symlink alias to HOME could bypass the whole-home file-search refusal,
and a directory in place of the pins file made an attempted write look
successful. The 03:00 review added visible pin/unpin confirmation and
restored the normal query after leaving the pins-only view. Real fzf
terminal tests repeatedly exercised pinning, a no-match pins query,
returning to normal search, and opening a literal file argument through
a fake tmux adapter.

A separate scan-only benchmark used a disposable directory with 20,000
eligible files and 1,000 excluded dependency files. Five warm Linux runs
gave median full-list times of 683 ms (non-Git) and 690 ms (Git). Both
returned exactly 20,000 paths. The fake fzf consumed the complete list:
this is neither interactive first-result latency nor a Mac benchmark.
The file scan is opt-in and streams; do not add an index or background
daemon without evidence that the current approach is a bottleneck.

The 03:00 candidate (`829ae20`) passed 143 Linux tests, with 30
tmux-socket-blocked failures and seven skips. At 05:30 a conflict-free
Git tree simulation combined that candidate with lifecycle tip `4073710`
without merging any branch. The disposable Git worktree passed 146 tests;
the same 30 named socket tests were blocked, and eight skipped (including
the additional private-server lifecycle check). An archive-only first
attempt could not satisfy four Git-checkout tests; those passed in the
proper disposable worktree. The separate contributor-docs branch also
had a conflict-free dry-run merge-tree result. None of this verifies
the real Mac UI or approves a merge.

### Test in this order, not on the live configuration

1. Fetch and use a detached worktree of `origin/herbie/picker-workflow`.
   It already includes the native launcher and search-and-launcher-polish
   branches; the older terminal and shortcut-menu work is in main.
   There is no need to separately merge those ancestors. Run
   `tests/run.sh --print-output-on-failure` from the worktree.
2. Follow the temporary HOME/private tmux server setup in
   [HANDOFF.md, section 7](HANDOFF.md#7-commands), replacing its historical
   checkout ref with `origin/herbie/picker-workflow`. Before starting the
   private server, create a disposable project named `xxx-yyy-mmm` in
   `$lab/Projects` and a file named `hello world.py` inside it.
   Use only that server and those scratch files.
3. Open Ctrl+F or Prefix f. Check existing session blocks and navigation.
   Search `x y m`, highlight the project, press Ctrl+G and verify the
   header says Pinned project. Ctrl+P should show only pins even if the
   prior query was different. Type a nonmatching query, then Ctrl+P:
   the original normal query should be restored. Enter should open/reuse
   the intended project. Ctrl+G again removes the pin, not the session.
4. Highlight that project and press Ctrl+T. Select `hello world.py`.
   Confirm a new Neovim window opens in the intended project and an existing
   modified buffer is undisturbed. Esc should back out without opening a
   file. Try Prefix Tab, Prefix d, and both Prefix / and Prefix ?; confirm
   the [original status bar and on-demand guide](PREFIX_HINTS.md) on the private server. Check normal
   typing, Shift+J/K, arrows and rapid query-plus-Enter as before.
5. Run `tools/launcher/install.sh --check` on the Mac, then follow the
   [TenDesks trial](../../launcher/MAC_CHECK.md). Leave Raycast installed.
   Real AppKit rendering, yabai focus, Cmd+D and optional on-device
   questions need a Mac; the cloud did not verify them.
6. Separately test `herbie/ghostty-tmux-lifecycle` using its
   [lifecycle checklist](https://github.com/BipinBelbase/dotfiles/blob/herbie/ghostty-tmux-lifecycle/docs/config-reference/tmux/REFERENCE.md#mac-lifecycle-verification-before-merging).
   Review `herbie/final-engineering-review` last. Recheck against current
   main, run the combined tests, then decide whether to merge. No branch
   should be deleted before the exact integrated revision passes on Mac.
   Stop at a failure and record the command, expected result and observation.

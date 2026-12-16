# yabai upstream contribution Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Offer our scripting-addition robustness work to asmvik/yabai as a small, reviewable branch on top of the community macOS 27 fix, plus one plain issue comment.

**Architecture:** Branch `sa-robust-lookup` = upstream `master` (`b96339d`) + LCS-Dev-Ergos's `fix/macos-27-scripting-addition` (3 commits, rebased) + cyanonoob's attrib relaxation (1 commit) + our 3 commits. Our commits only add: a whole-`__TEXT` unique-match *fallback* after the existing windowed search, a `Spaces`-by-class-name lookup, and a read-only `dock-check` tool. Nothing else changes.

**Tech Stack:** C / Objective-C (MRC in the payload), clang via `xcrun`, yabai's `tests/` harness (`TEST_FUNC`, `TEST_CHECK`).

**Spec:** `docs/YABAI_TROUBLESHOOTING.md` (sections "Verified: macOS 27.3" and "Prepared: macOS 27.3"), and the current working code on `~/src/yabai` branch `macos-27-robust-sa` (`a7ee3f4`).

## Global Constraints

- PRs are disabled upstream (0 ever). Deliverable = public branch on `BipinBelbase/yabai` + one comment on asmvik/yabai#2832. Nothing is posted without the user approving the exact text.
- Zero behavior change where the old code worked: on every macOS version the existing `hex_find_seq(baseaddr + get_X_offset(os), get_X_pattern(os))` runs first; the new search runs only when it returns 0.
- Only the running OS version's patterns are ever used (proof: the 14.1 `fix_animation` pattern matches once at the wrong address `0x1a81b4` on the 27.2.1 Dock).
- Match upstream style: 4-space indent, `static` helpers, `[yabai-sa] ...` NSLog prefix, short comments, no new dependencies.
- Commit subjects in the maintainer's style: lowercase, imperative, short, issue number first when there is one (e.g. `#2832 scripting-addition: fall back to unique whole-__TEXT search`). Bodies ≤ 6 lines, facts only.
- Credit other people's work in their own commits (keep LCS-Dev-Ergos's authorship from his branch; cyanonoob's change in a commit that says so). No AI attribution lines.
- `OSAX_VERSION` bumps once, in our first commit, to the next free number after the base branch's value.
- Do not touch `src/` outside `src/osax/` and `src/sa.m`; no reformatting.

## Review Focus

1. Dock just restarted (dock_did_restart reload) and `Spaces` is not allocated yet: 0 instances, pattern result kept, no crash. Test: `osax_instance_search_none` (Task 3).
2. Two `Spaces` instances alive (old one not yet freed): refuse, keep pattern result. Test: `osax_instance_search_two` (Task 3).
3. The malloc zone is locked during enumeration: the recorder must not allocate, log or message objects. Checked in review of Task 3 (no `NSLog`/`objc_msgSend` inside `instance_search_record`).
4. Older macOS / Intel where the windowed search already works: result must be byte-identical to before. The payload is static Dock code the harness cannot load, so this is pinned by review: in Task 2 every `hex_find_seq(baseaddr + get_X_offset(os), ...)` line stays unchanged and runs first.
5. Pattern strings with a trailing space, lowercase hex or a leading `?` token: parsed the same as the old parser. Test: `osax_pattern_parse` (Task 2).

---

### Task 1: Base branch

**Files:** none changed by us.

**Interfaces:**
- Produces: worktree `~/src/yabai-upstream` on branch `sa-robust-lookup` that builds, with `OSAX_VERSION` = base value V.

- [x] **Step 1:** `git -C ~/src/yabai fetch origin && git -C ~/src/yabai fetch lcs fix/macos-27-scripting-addition`
- [x] **Step 2:** `git -C ~/src/yabai worktree add -b sa-robust-lookup ~/src/yabai-upstream origin/master`, then `git cherry-pick origin/master..lcs/fix/macos-27-scripting-addition` (3 commits; authorship preserved). Resolve conflicts against `b96339d` keeping master's code where both touch the same macOS 27 gates.
- [x] **Step 3:** Apply cyanonoob's `sa.m` attrib relaxation as its own commit, subject `#2832 sa: require only available attributes on macOS 27`, body `From cyanonoob in #2832.` Take the hunk from `git diff fdb6113 6827e12 -- src/sa.m` (only the attribute check, nothing else).
- [x] **Step 4:** `make install` → expect exit 0 and `bin/yabai`; `cd tests && make` → expect all `success`.

### Task 2: Unique whole-__TEXT fallback

**Files:**
- Create: `src/osax/pattern_search.h`
- Modify: `src/osax/payload.m` (add `hex_find_unique`, change the 7 lookups), `src/osax/common.h` (`OSAX_VERSION` V+1), `makefile` (osax deps), `CHANGELOG.md` (Unreleased)
- Test: `tests/src/osax.m` (new; `#include "osax.m"` in `tests/src/tests.m` next to `area.c`, tests added to `TEST_LIST`; the harness builds MRC, native arch)

**Interfaces:**
- Produces: `static inline int64_t pattern_find_unique(const uint8_t *start, uint64_t size, const char *pattern, int *count)` returns offset of the only match or -1, `*count` ∈ {0,1,2}; `static inline int pattern_parse(const char *pattern, uint8_t *bytes, uint8_t *mask)` (max 512 bytes). In `payload.m`: `static uint64_t hex_find_unique(const char *name, const char *pattern)`; each lookup is `hex_find_seq(...)`, then `hex_find_unique(...)` only if that returned 0.

- [x] **Step 1: Write failing tests** in `tests/src/osax.m`:
  - `osax_pattern_parse`: `"7F 23 03 D5 ?? e1"` → 6 bytes, mask `{1,1,1,1,0,1}`, `bytes[5] == 0xE1`; `"AA BB "` → 2 bytes.
  - `osax_pattern_unique`: buffer `{0x00,0xAA,0xBB,0x00}` + `"AA BB"` → offset 1, count 1; buffer with two `AA BB` → -1, count 2; absent → -1, count 0; `"?? ??"` → -1.
- [x] **Step 2:** `cd tests && make` → FAIL (`pattern_find_unique` undefined).
- [x] **Step 3:** Implement `pattern_search.h` (port from `a7ee3f4`, trimmed comments). In `payload.m` keep `hex_find_seq` unchanged; add `hex_find_unique` (logs `[yabai-sa] %s: no unique match in __TEXT` only when it also fails); each of the 7 lookups becomes `hex_find_seq(base + offset, pattern)` then, if 0, `hex_find_unique(name, pattern)` with a log line `[yabai-sa] %s found by __TEXT search` when the fallback is what found it.
- [x] **Step 4:** `cd tests && make` → all `success`; `make install` → exit 0.
- [x] **Step 5:** CHANGELOG Unreleased: `- Scripting-addition falls back to a unique match over the whole Dock __TEXT when a pattern is not found from its version start offset [#2832](https://github.com/asmvik/yabai/issues/2832)`. Commit `#2832 scripting-addition: fall back to unique whole-__TEXT pattern search`.

### Task 3: Spaces by class name

**Files:**
- Create: `src/osax/instance_search.h`
- Modify: `src/osax/payload.m` (after the dock_spaces lookup), `makefile` (osax deps), `CHANGELOG.md`
- Test: `tests/src/osax.m` (test classes `OsaxProbe`, `OsaxProbeChild : OsaxProbe` declared there)

**Interfaces:**
- Consumes: nothing from Task 2.
- Produces: `static inline id instance_search_single(Class cls, int *count)` (exact class, nil unless exactly one live instance), `static inline uintptr_t instance_search_isa_mask(void)` (0 if no mask fits).

- [x] **Step 1: Write failing tests:** `osax_instance_search_none` (0 → nil, count 0), `osax_instance_search_one` (1 among 20000 NSObjects + 1 subclass instance → that object, count 1), `osax_instance_search_two` (2 → nil, count 2), `osax_instance_isa_mask` (≠ 0).
- [x] **Step 2:** `cd tests && make` → FAIL.
- [x] **Step 3:** Port `instance_search.h` from `a7ee3f4`. In `payload.m`: look up `Spaces`; accept only if `respondsToSelector:@selector(spacesForDisplay:)` and `class_getInstanceVariable(cls, "_displaySpaces")`; if accepted and `dock_spaces` is nil, use it; if both exist and differ, log `[yabai-sa] dock.spaces: pattern and class lookup disagree` and keep the class result; always log `[yabai-sa] Spaces by class: %d instance(s)`.
- [x] **Step 4:** `cd tests && make` → all `success` (also build `-arch arm64e` once by hand: `xcrun clang -arch arm64e ...` same flags → run → success).
- [x] **Step 5:** CHANGELOG: `- Scripting-addition also locates the Dock Spaces object by class name, so space focus no longer depends on the dock.spaces pattern [#2832](...)`. Commit `#2832 scripting-addition: find Spaces object by class name`.

### Task 4: dock-check

**Files:**
- Create: `src/osax/dock_check.m`
- Modify: `makefile` (`dock-check` target, `.PHONY`), `CHANGELOG.md`

**Interfaces:**
- Consumes: `pattern_find_unique` (Task 2), the `get_*_pattern` tables.
- Produces: `bin/dock-check [path] [major.minor]`, prints report, exit 0 = every pattern for that OS matches exactly once. No files written (the user's dotfiles wrapper saves reports).

- [x] **Step 1:** Port `dock_check.m` from `a7ee3f4`, removing the save-to-`~/.local/state` block.
- [x] **Step 2:** `make dock-check && ./bin/dock-check` on 27.3 → `Result: OK`, offsets `0x2fcb8 0x1969e8 0x13458c 0x195274` / `0x2effc 0x18b8c8 0x12ca20 0x18a19c`; `./bin/dock-check /System/Library/CoreServices/Dock.app/Contents/MacOS/Dock 14.1` → exit 1.
- [x] **Step 3:** CHANGELOG: `- Add make dock-check: read-only check of the Dock binary against the scripting-addition patterns`. Commit `scripting-addition: add read-only dock-check tool`.

### Task 5: Live verification on macOS 27.3 (with rollback)

- [x] **Step 1:** Back up: `cp /opt/homebrew/bin/yabai ~/dotfiles-backups/2026-12-16-before-macos-27.3/yabai-2.1.33-installed`.
- [x] **Step 2:** Sign by hash and install by rename (runbook): `codesign -fs 30D883363DD8BBB5E691DA9925D9B1B90248D5CF bin/yabai`, `cp … yabai.new && mv -f …`, `yabai --version` prints a version. User runs `~/.config/yabai/wm-doctor.sh after-upgrade` (sudo).
- [x] **Step 3:** Verify: doctor shows new payload version and `0x4D`; `/usr/bin/log show --last 5m --predicate 'process == "Dock"' | grep yabai-sa` shows `Spaces by class: 1 instance(s)` and no `disagree`; focus 2 → query 2 → back (3×); `window --space` 2 → query → back; `killall Dock` → reloaded. Restore Space/window after each.
- [x] **Step 4:** On any failure: reinstall `yabai-2.1.33-installed` by rename + `after-upgrade`, stop, report.

### Task 6: Publish branch and update dotfiles

- [x] **Step 1:** `git push -u fork sa-robust-lookup`. Keep `macos-27-robust-sa` (it is what was verified earlier today).
- [x] **Step 2:** Regenerate `~/dotfiles/docs/patches/yabai-macos-27.3.patch` from the installed tree; update the runbook "Source:" bullet to the new branch; dotfiles tests pass; commit and push.

### Task 7: Issue comment (user approves before posting)

- [ ] **Step 1:** Draft ≤ 15 lines, first person, plain sentences, no headings or bold, numbers and hashes in code spans: what was tested (27.3 `26C62`, Dock hash, offsets, attrib), what the branch adds in one line each, what was not tested, the branch link. Mention LCS-Dev-Ergos and cyanonoob by name without `@`.
- [ ] **Step 2:** Show the user the exact text; post with `gh issue comment 2832 -R asmvik/yabai --body-file <file>` only after a clear yes.

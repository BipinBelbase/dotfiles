# yabai and skhd: diagnose before changing the workflow

The intended setup is **Cmd+number → skhd → yabai → instant Space focus**.
`Cmd+Shift+number` moves a window without following; `Cmd+Ctrl+number` moves
and follows. `Option+[` / `Option+]` select adjacent Spaces. Preserve these.

A request to debug does not authorize replacing this workflow with native
Control shortcuts or another window manager. Explain settings changes and ask
first unless the current conversation explicitly authorizes them. Do not change
Mission Control, animations, Accessibility, SIP, or sudo permissions speculatively.
A source patch is preferable when the actual problem is a changed Dock API.

## Start with the local evidence

1. Read `AGENTS.md`, inspect `git status` and config symlinks. Active sources are
   `stow/skhd/.config/skhd/skhdrc` and `stow/yabai/.config/yabai/yabairc`.
   Keep `archive/legacy-root` frozen.
2. Run `~/.config/yabai/wm-doctor.sh report` in a normal Terminal. Restricted
   agent sandboxes may block process lists and Unix sockets; repeat the read-only
   query outside the sandbox before declaring either service dead.
3. Check `sw_vers`, `uname -m`, installed executable path, and signing requirement:
   `codesign -d -r- /opt/homebrew/bin/yabai`. Compare installed and source binaries
   with `shasum -a 256`. The version string alone cannot identify a local patch.
4. Inspect **`~/src/yabai`** before assuming the installed build is stock upstream:
   `git -C ~/src/yabai status --short` and `git -C ~/src/yabai log -3 --oneline`.
   Preserve local changes. Do not reset this checkout or blindly run a fork's
   `install-local` target.
5. Read the payload handshake with `python3 ~/.config/yabai/wm-payload-status.py`.
   This is read-only: it never injects, restarts, or changes Spaces. The doctor
   calls it automatically when Python is available. An unavailable socket and an
   injected payload with **zero capabilities** are different failure modes.
6. Compare new log output around a reproduced failure. Old log messages survive
   repairs. `loginwindow` Secure Keyboard Entry failures during login do not prove
   that input is currently blocked. Don't toggle security settings from old logs.

Both current labels are `com.asmvik.yabai` and `com.asmvik.skhd`. The doctor also
recognizes legacy `com.koekeishiya.*` labels; investigate duplicate labels rather
than installing another service.

## Login agent cleanup on 2026-12-27

On macOS 27.3.1 (26C91), the current and legacy yabai login plists both
pointed to the same signed fork binary with RunAtLoad enabled. Only
`com.asmvik.yabai` was running. The inactive legacy plist was backed up
under `~/dotfiles-backups/legacy-yabai-20261227-Xz3LeH/` with its prior state.
The original plist remains in place. Only its launchd label was disabled.
Neither service was restarted. No binary, payload or sudo rule was replaced.

Check again after a normal login. Expect the current labels enabled, the old
yabai label disabled and only the two current labels loaded.

```sh
launchctl print-disabled "gui/$(id -u)" | grep -E 'yabai|skhd'
~/.config/yabai/wm-doctor.sh report
```

To reverse the disable if deliberately returning to the legacy agent, use
`launchctl enable "gui/$(id -u)/com.koekeishiya.yabai"`. Avoid enabling both
at login. An enabled label by itself does not mean a service is loaded.

The installed binary still matched the signed hash below, with live payload
2.1.32 and capabilities 0x4D. The newer 2.1.34 source was not installed.
The [live test](config-reference/yabai/REFERENCE.md#repeat-the-live-space-test)
verified all 30 numbered shortcuts, Ctrl + Tab in both directions, both
brackets and Finder routing. A fresh login has yet to be tested.

## Separate the failing layers

- **Direct yabai focus fails:** inspect the Dock payload, local patch, current
  Dock binary and OS APIs. Editing skhd shortcuts cannot repair this layer.
- **Direct focus works, Cmd+number fails:** inspect active skhd config, service,
  input permissions, Secure Keyboard Entry, and shortcut conflicts.
- **Only move-and-follow fails:** verify the window move separately. Keep `&&`
  between moving and following, so a failed move cannot unexpectedly change focus.
- **Failure after a yabai rebuild:** check signing identity and hash-pinned sudo
  authorization; an old hash is distinct from an incompatible payload.
- **Failure after a macOS update:** compare the exact OS build and Dock hash with
  the patch's tested builds. Apple can move signatures and change selectors.

A responsive yabai socket proves communication with the daemon only. In 7.1.25,
`space --focus` can return 0 after a payload no-op or unverified gesture fallback.
Always query the actual focused Space after a command. A full capability mask
also does not replace a live test.

Space-switch tests visibly move the user's desktop. Explain them first, save the
starting Space/window IDs, and restore them in a `finally`/trap path. Use tests
already authorized in the current conversation; ask before otherwise disruptive
live changes. Do not move or close unrelated windows.

## Verified repair: macOS 27.2, build 26B123 (2026-10-27)

The user reported direct switching worked on 27.1 and failed after installing
27.2. The local checkout was `fdb6113`, an early Golden Gate compatibility patch.
The installed payload was 2.1.30 and returned `0x00`. SIP was already disabled;
the sudo hash matched. Neither restarting yabai nor reloading the old payload
fixed switching. A temporary test of yabai's gesture fallback also failed.

The installed payload already contained macOS 27 acceptance code. An earlier
conclusion based only on upstream's version gate was incomplete. The concrete
27.2 differences were:

- `dock.spaces` moved before the old `0x30000` scan start.
- `currentSpaceForDisplayUUID:` disappeared; the replacement is
  `currentSpaceForDisplay:`, taking a display ID obtained through `displayForSPID:`.
- Function signatures differ between the `arm64e` and `arm64e.x1` Dock slices.
- The old desktop-picture manager API is gone; do not invent its capabilities.

The reviewed [27.2 patch report](https://github.com/asmvik/yabai/issues/2832)
provided signatures, the new selector path and missing-display guards. It was
reviewed and built separately before approval to install. The complete applied
source patch is [patches/yabai-macos-27.2.patch](patches/yabai-macos-27.2.patch),
relative to upstream commit `dd845723416f5fe92af49fad5ebab00369e07edd`.
Additional local changes:

- Payload version **2.1.32**, forcing replacement of old 2.1.30 payloads and
  avoiding collision with other forks' 2.1.31 builds.
- macOS 27 validation requires **0x4D**: Dock spaces, add, remove and animation.
  Removed DPPM/move-Space and unused front-window hooks are not falsely required.
  Other OS versions retain their previous validation requirements.
- Build dependencies include `common.h`, `arm64_payload.m` and `x64_payload.m`,
  preventing stale generated payloads after signature or version edits.

Exact tested Dock SHA256:
`522c82e356484f3efca80f08b9720ba074a7ec8e6c06e4cf64426182032b7ece`

All four signatures matched once in each slice, within the payload scan windows:

| Target | arm64e offset | arm64e.x1 offset |
|---|---|---|
| dock.spaces | `0x2fbb8` | `0x2ef08` |
| add_space | `0x18a750` | `0x17feb4` |
| remove_space | `0x12dbcc` | `0x1265a0` |
| animation | `0x188fdc` | `0x17e788` |

Offsets are evidence for **this Dock**, not constants to reuse blindly after
another update. Static matches alone do not establish runtime compatibility.

## Verified: macOS 27.3, build 26C62 (2026-12-16)

Installed with payload 2.1.33 already in place (see the patch below). After the update:

- `dock-check`: Dock SHA256 `76d984d20013f6270edf3bd354783b6be20cf17860d0220ae2bfd81b5bda744b`;
  every pattern unique. arm64e: dock_spaces `0x2fcb8`, add_space `0x1969e8`,
  remove_space `0x13458c`, animation `0x195274`. arm64e.x1: `0x2effc`, `0x18b8c8`,
  `0x12ca20`, `0x18a19c`. These equal the 27.3 beta 2 values reported in #2832.
- Payload log after `killall Dock` (the `dock_did_restart` hook reloaded it):
  `Spaces by class name: 1 instance(s)`, `pattern and class-name search agree`,
  dock.spaces global `0x33B080`. Doctor: payload 2.1.33, capabilities 0x4D.
- `yabai -m space --focus 2` and back, three times: focused Space confirmed by
  query each time, 66–76 ms including the query.
- `yabai -m window <id> --space 2` and back on the focused Ghostty window: query
  showed Space 2, then 3. No `Rejecting bridged window management operation` in
  the log. Stock 7.1.25 fails this on 27.3 (#2853).
- Read `/usr/bin/log`, not `log`: the user's shell defines a `log` function.

## Prepared: macOS 27.3 (2026-12-16, before installing)

Upstream (`asmvik/yabai`) has not released a macOS 27 scripting-addition fix:
latest release is v7.1.25 and master only has Mission Control fixes. The work is
in open issues [#2832](https://github.com/asmvik/yabai/issues/2832) and
[#2853](https://github.com/asmvik/yabai/issues/2853). Reports there on 27.3 beta 2
(`26C5047e`) show:

- **Space focus (Cmd+number) should keep working.** All four Dock patterns still
  match inside this patch's scan starts (`0x20000`, `0x160000`, `0x120000`,
  `0x160000`); payload attrib `0x4D`. Confirmed on final 27.3 (`26C62`) above.
- **Moving windows (Cmd+Shift+number, Cmd+Ctrl+number) is expected to break.**
  `yabai -m window --space N` exits 0 but the window stays. The log shows
  `Rejecting bridged window management operation SLSBridgedMoveWindowsToManagedSpaceOperation`.
  WindowManager rejects every bridged move from a client on 27.3; a move sent
  from the Dock's connection (the payload) still works.

Patch: [patches/yabai-macos-27.3.patch](patches/yabai-macos-27.3.patch), on top of
the 27.2 work in `~/src/yabai`. It contains four changes:

1. **Window moves:** `src/space_manager.c` tries the scripting addition before the
   bridged call (from LCS-Dev-Ergos in #2832).
2. **Whole-__TEXT unique search:** `src/osax/payload.m` no longer scans
   `0x1286a0` bytes from a per-version start offset (the reason functions that
   moved below the start broke 27.2). It scans the Dock's whole `__TEXT` and uses a
   pattern only if it matches exactly once; otherwise it logs
   `pattern matched ... in __TEXT; not using it` and leaves that capability off.
   Shared code is in `src/osax/pattern_search.h`. Payload version **2.1.33**.
3. **`make dock-check`:** builds `bin/dock-check`, which runs the same search on
   the Dock file on disk (read-only, no sudo) and saves the result to
   `~/.local/state/yabai/dock-<sha256 prefix>.txt`. Exit 0 means every pattern for
   this macOS matched exactly once.

4. **Space focus without patterns:** focus needs only the Dock's `Spaces`
   object; everything else is SkyLight calls and named Objective-C methods. The
   payload now also finds that object by class name: it walks the Dock's malloc
   zones for the single live instance of `Spaces` (`src/osax/instance_search.h`,
   the technique lldb's heap tools and FLEX use), requires `spacesForDisplay:` and
   `_displaySpaces`, and logs `Spaces by class name: N instance(s)` and whether
   it agrees with the pattern. It is preferred when found; the pattern is the
   fallback. On 27.2.1 the Dock has `Spaces._displaySpaces` and
   `DockCore.DisplaySpaces._currentSpace`; `dock-check` reports whether these names
   are present. `make instance-search-test` (arm64e, needs `-arm64e_preview_abi`)
   passed: one instance among 20,000 objects found, subclasses ignored, two
   instances refused. Live on 27.2.1 (2026-12-16): `Spaces by class name: 1 instance(s)`,
   `pattern and class-name search agree`; Cmd+number, Cmd+Ctrl+3 (move and follow)
   and Option+[ / ] all worked.

Only the running macOS version's patterns are used. Trying other versions'
patterns is unsafe: on the 27.2.1 Dock, the macOS 14.1 `fix_animation` pattern
matched exactly once at the wrong address (`0x1a81b4`, correct `0x188fdc`).
Aliasing to older tables also crashed the Dock in #2832.

Verified on macOS 27.2.1 (26B131), not live: the patch applies to `~/src/yabai`,
builds with no warnings, and `dock-check` found all 8 offsets recorded above in
both slices. Installed and loaded on 27.2.1 on 2026-12-16: payload 2.1.33, 0x4D.

Install it while still on 27.2.1 so a failure can't be confused with the OS update.
Two traps hit on 2026-12-16:

- The login keychain has two certificates labelled `yabai-cert`; only
  `30D883363DD8BBB5E691DA9925D9B1B90248D5CF` has a private key. `codesign -fs yabai-cert`
  fails as "ambiguous" and leaves the binary unsigned, which macOS kills (`Killed: 9`).
  Sign with the SHA-1 instead.
- Overwriting `/opt/homebrew/bin/yabai` in place with `cp` reuses the inode and macOS
  kills it on launch even when correctly signed. Copy to a new file and `mv` it over.

Current source (since 2026-12-16 evening): `~/src/yabai-upstream`, branch
`sa-robust-lookup`. The patch is now `git diff b96339d HEAD` (upstream master), so
apply it to a clean upstream checkout, not to `~/src/yabai`'s older branch. The
payload it builds is **2.1.34** and logs `Spaces by class: 1 instance(s)`; a
`disagree` line means the pattern and class lookups found different objects.

2.1.34 (commits `9d9c4bb`, `dec25fa`, not installed yet) restores the
scripting-addition fallback for window moves on macOS before 27, adds
`tests/src/space_move.c` (run with `make -C tests`), and moves the payload off
2.1.32 so that both rollback builds (2.1.32 and 2.1.33) reinstall their own
payload. The installed state below stays 2.1.32 until it is installed.

```sh
cd ~/src/yabai-upstream          # or: git checkout b96339d && git apply <patch>
make install && make dock-check
./bin/dock-check                 # must end with "Result: OK"
codesign -fs 30D883363DD8BBB5E691DA9925D9B1B90248D5CF bin/yabai
codesign -d -r- bin/yabai        # must say identifier "com.asmvik.yabai"
cp bin/yabai /opt/homebrew/bin/yabai.new && mv -f /opt/homebrew/bin/yabai.new /opt/homebrew/bin/yabai
yabai --version                  # must print a version, not "Killed: 9"
~/.config/yabai/wm-doctor.sh after-upgrade   # new sudo hash, --load-sa, restart
~/.config/yabai/wm-doctor.sh diagnose        # expect payload 2.1.34, capabilities 0x4D
log show --last 5m --predicate 'process == "Dock"' | grep yabai-sa   # expect "Spaces by class: 1 instance(s)", no "disagree"
```

Then test Cmd+2, Cmd+Ctrl+3 and Option+[ / ]. After updating to 27.3, run
`~/src/yabai/bin/dock-check` first, then `wm-doctor.sh diagnose` and the same
shortcuts. If dock-check is NOT OK, the Dock needs new patterns; record its output
in #2832 instead of trying other versions' patterns.

Undo: `cp ~/dotfiles-backups/2026-12-16-before-macos-27.3/yabai-2.1.33-installed /opt/homebrew/bin/yabai.new && mv -f /opt/homebrew/bin/yabai.new /opt/homebrew/bin/yabai`,
then `wm-doctor.sh after-upgrade`. That reloads the earlier 2.1.33 payload (source:
`~/src/yabai` branch `macos-27-robust-sa`). Its sudo rule is backed up as
`sudoers.d-yabai-2.1.33` in the same folder.

## Installed state and evidence

- Installed binary: `/opt/homebrew/bin/yabai`, reporting `yabai-v7.1.25`.
- Signed binary SHA256:
  `8610ee0db9b76b9e7e3569b264effd5c026645b9903525ec6879e5f419fb09fb` (branch
  `sa-robust-lookup` at `bf7845b`, 2026-12-16 evening). Before it:
  `48a57d19…` (`macos-27-robust-sa`, payload 2.1.33); the 27.2-only build was `6d412ac1…`.
- Stable signing identity: existing `yabai-cert`; the designated requirement
  remains identifier `com.asmvik.yabai` with the same signing certificate.
- Installed Dock payload: **2.1.32** (from `sa-robust-lookup`), live capability mask **0x4D**.
- Installed source: `~/src/yabai-upstream` (git worktree of `~/src/yabai`), branch
  `sa-robust-lookup`, pushed to https://github.com/BipinBelbase/yabai/tree/sa-robust-lookup.
  On upstream master `b96339d`: LCS-Dev's three macOS 27 commits (authorship kept),
  cyanonoob's `sa.m` attribute change (credited), then ours: whole-`__TEXT` unique
  fallback (only when the per-version search fails), `Spaces` by class name (macOS 27+,
  or when the pattern fails), `dock-check`, and SA-first window moves limited to macOS 27.
  Live on 27.3 (26C62): Dock restart reloads it, `Spaces by class: 1 instance(s)`, no
  disagree; space focus 3/3 (31-40 ms); window move to Space 2 and back; tests 8/8.
- Previous source (rollback only): `~/src/yabai`, local branch `macos-27-robust-sa`
  (`a7ee3f4`), on upstream `dd84572` plus the community 27.0 beta commit `fdb6113`. It
  built `yabai-2.1.33-installed`. Removed on 2026-12-16 as superseded: that branch on the
  public fork, the local `macos-27-temporary-patch` branch and the old git stash.
- Upstream: findings posted to asmvik/yabai#2832 on 2026-12-16
  (https://github.com/asmvik/yabai/issues/2832#issuecomment-7770621195).
- Backups: the original `~/dotfiles-backups/2026-10-27-space-fix/` backup (pre-patch
  binary, evidence JSONs) was deleted on 2026-12-16. The working patched setup on
  macOS 27.2.1 (26B131) is backed up in `~/dotfiles-backups/2026-12-16-before-macos-27.3/`:
  skhd binary, payload bundle, launch-agent plists, `symbolichotkeys.plist`, a
  `state-27.2.1.txt` report with the binary and Dock hashes, and `sudoers.d-yabai`
  (the hash-pinned rule for the original binary). The original signed yabai binary in
  that folder was overwritten by the sudo-rule copy on 2026-12-16;
  `yabai-2.1.32-rebuilt` replaces it: the same source minus the 27.3 patch, signed
  with the same certificate and identifier (SHA256 prefix `9a4ec24a1dd18db8`,
  not byte-identical to the original `6d412ac1`).

Verified on this Mac after installation:

- Direct yabai focus to Spaces 3, 1, 10 and 2 reached the correct state; observed
  command-plus-query times were 38–59 ms (not a visual frame-time measurement).
- All ten original Cmd+number events and both Option+bracket events reached the
  expected Spaces. Cmd+Ctrl+3 moved the focused window and followed it.
- Window and focus were restored to Space 2 afterward.
- Restarting Dock automatically reloaded payload 2.1.32 through the existing
  `dock_did_restart` hook; direct switching still passed afterward.
- The six existing window-manager tests passed. These tests do not replace the
  live checks above. Creating/destroying Spaces and moving entire Spaces between
  displays were not live-tested as part of this switching repair.

Moving entire Spaces between displays remains unsupported by this patch;
**moving windows** between existing Spaces is a separate operation and passed
in the move-and-follow test. Don't describe the patch as full macOS 27 support.

## Rebuild and recovery

For this exact source baseline, a separate candidate can be reconstructed without
changing the live installation:

```sh
build_dir=$(mktemp -d /tmp/yabai-review.XXXXXX)
git -C "$HOME/src/yabai" archive dd845723416f5fe92af49fad5ebab00369e07edd | tar -x -C "$build_dir"
cd "$build_dir"
git apply "$HOME/dotfiles/docs/patches/yabai-macos-27.2.patch"
make install
```

In this upstream makefile, `make install` **only builds `bin/yabai`**; it does not
copy it to PATH. Review the makefile again if the source changes. The user's local
fork's separate `install-local` target performs consequential installation actions.

Before an approved replacement: back up binary, payload and sudo rule; verify the
candidate against the current Dock; sign with the existing certificate; verify
its designated requirement; calculate the **signed** binary's hash. Update only
the existing hash-pinned `--load-sa` rule and validate it with `visudo` before
loading. Keep root operations scoped. Never replace the rule with blanket sudo.
The existing `wm-doctor.sh after-upgrade` refreshes authorization, but does not
repair incompatible source or guarantee a matching Dock payload.

After loading, verify the actual payload version and capability mask. Reload or
restart the service only as needed; test direct focus and original shortcuts,
then the Dock-restart hook. If a candidate fails, restore the backed-up binary,
payload bundle and original sudo rule together, restart Dock and services, and
report the precise failure. Do not silently switch to a different backend.

## Native workaround was removed

During the initial incorrect approach, native shortcut IDs 118–127 and 79/81 were
enabled and skhd's Space bindings were forwarded to them. These **twelve entries
were restored exactly** from the pre-change backup, preserving unrelated settings.
The active skhd bindings and existing tests are back to their original yabai-based
versions. No native forwarding, extra switcher, or animation preference change
remains. The original native preference export is `symbolichotkeys.plist` in the
backup directory above; the twelve-entry before/after record is retained there.

Do not import that entire old preference snapshot during future repairs: the
user may have since changed unrelated shortcuts. Restore only an identified
change, after checking its current value and obtaining authorization.

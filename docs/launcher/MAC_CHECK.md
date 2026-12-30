# Try TenDesks in 15 minutes

Use the detached integration checkout from the [single Mac checklist](../INTEGRATION_CHECK.md).
Keep your live checkout on its usual branch. Pause at any failure and keep Raycast installed.

## Minutes 0–4 · Leave Cmd+D alone

1. Note the current desktop, front window and open apps. Use disposable
   windows only. Run the [build and install commands](README.md).
2. Double-click TenDesks in ~/Applications. Confirm immediate typing,
   ten tiles, large real icons, desktop numbers in the upper-left, and a separate
   Current label at the upper-right. Check spacing and readable labels on your
   MacBook display; move the selection away from Current and make sure both
   states remain distinguishable. Empty tiles should say Empty. Click outside
   to dismiss. Open again. Check Activity Monitor shows one TenDesks process.
3. Type hjkl and confirm the letters appear. Shift+H/J/K/L moves and enters
   navigation, where plain h j k l and arrows also move. i and / return to
   typing. One Esc closes from search, results and navigation.
   Try Return on an empty desktop and 0 in navigation. Check Spaceman and
   `/opt/homebrew/bin/yabai -m query --spaces --space` after switching.

## Minutes 4–9 · Check targets

1. Try Finder and Calculator. Check the icons beside Open and Focus, the
   desktop number beside Focus and the numbered symbol beside Go. Click an
   icon to confirm it selects the same target as the row.
   Launch a closed routed app and confirm placement.
   Search again and verify its PID stays the same. Move a disposable window,
   hide or minimize it and pick it by title. Check the actual window using
   `/opt/homebrew/bin/yabai -m query --windows --window`.
2. Check two windows of one app, a desktop containing more than three apps,
   a long title and no matches. Ensure the per-app counts and overflow summary
   fit, and hovering over the tile shows its full app list. Check light and
   dark appearance, VoiceOver's label for a tile, and that clicking an icon,
   number or tile label selects the tile. Close a target
   between searches and refresh. If yabai is already unavailable, check the
   warning and app search. Do not stop a service to simulate this.
3. Try `? What is a prime number?`, copy the answer or check the unavailable
   message. Cancel with Esc. Check the panel on another display if available.

## Minutes 9–13 · Optional Cmd+D trial

1. In Raycast press Cmd+, and open General. Record the Raycast Hotkey.
   Clear Cmd+D using the clear control or assign an unused temporary chord.
   Verify Cmd+D no longer invokes Raycast.
2. Confirm `~/.config/skhd/skhdrc` links to your maintained file. Save a
   private backup and check there is no other Cmd+D binding. Add only this
   line alongside the application launchers, outside the blacklist.

   ```text
   cmd - d : /usr/bin/open "$HOME/Applications/TenDesks.app"
   ```

3. Run `skhd -r` to [reload the configuration](https://github.com/asmvik/skhd#usage).
   From Ghostty, Zen, Chrome and Spotify try Cmd+D to open and Cmd+D again
   to close. Check typing and focus. Confirm Cmd+2, Cmd+3, Ctrl+Tab and
   Option+brackets still work. Keep Cmd+Space unchanged.

## Minutes 13–15 · Roll back

Remove just the added line, save and run `skhd -r`. Run
`open -a Raycast`, press Cmd+, and set General → Raycast Hotkey back to
Cmd+D. Test it twice. Quit TenDesks in Activity Monitor and optionally run
`tools/launcher/install.sh --uninstall`. Close only test windows and restore
your starting desktop and focus. Only you should ever uninstall Raycast.

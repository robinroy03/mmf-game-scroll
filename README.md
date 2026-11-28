# mmf-game-scroll

Stops the Minecraft hotbar from jumping several slots per wheel notch when you use
[Mac Mouse Fix](https://github.com/noah-nuebling/mac-mouse-fix) on macOS.

Mac Mouse Fix's smooth scrolling turns one wheel notch into a burst of small scroll events.
Minecraft counts those as several steps, so the hotbar skips slots. Mac Mouse Fix 3 has no
per-app settings, so the usual workaround is to switch its scrolling off by hand every time
you play.

This is a small background program that does it for you. While Minecraft is the frontmost
app it sets Mac Mouse Fix's scroll **Smoothness** to **Off**. When you switch to another app
or quit the game it puts your previous setting back. Your scroll direction, scroll speed,
button remaps and pointer settings are not touched.

## Requirements

- macOS (only tested on Apple Silicon, macOS 27.2)
- Mac Mouse Fix 3, opened at least once (tested with 3.1.0)
- Minecraft: Java Edition from the official launcher
- Xcode Command Line Tools, for the Swift compiler: `xcode-select --install`

Tested with a Logitech G402. It needs no Accessibility or other privacy permission.

## Install

```sh
git clone https://github.com/robinroy03/mmf-game-scroll.git
cd mmf-game-scroll
./install.sh
```

`install.sh` compiles `main.swift`, puts the binary in
`~/Library/Application Support/mmf-game-scroll/`, and registers a login agent
(`~/Library/LaunchAgents/local.mmf-game-scroll.plist`) so it starts with your Mac.
macOS may show a "Background Items Added" notification.

Run `./install.sh` again after pulling an update or editing `main.swift`.

## Check that it works

1. Switch into Minecraft and scroll the hotbar. It should move one slot per notch.
2. Switch back out. Scrolling in other apps should be smooth again.

Each switch is written to `~/Library/Application Support/mmf-game-scroll/log.txt`:

```
2026-11-28T13:56:18Z game in front: applied [Scroll.smooth]
2026-11-28T13:57:02Z game not in front: restored [Scroll.smooth]
```

If the hotbar still skips slots, or needs more than one notch per slot, toggle
**Options → Controls → Mouse Settings → Discrete Scrolling** in Minecraft and try again.

## Uninstall

```sh
./uninstall.sh
```

This stops the agent, restores your Mac Mouse Fix setting if it was switched off, and
removes the files `install.sh` created.

## How it works

- It listens for app-activation notifications and checks whether the frontmost app is
  Minecraft. The Minecraft Java process has no bundle ID, so it is matched by its
  executable: a `java` binary whose path contains `minecraft`.
- When the game comes to the front, it sets `Scroll.smooth` to `off` in
  `~/Library/Application Support/com.nuebling.mac-mouse-fix/config.plist` and remembers the
  old value in `saved-values.plist`.
- The Mac Mouse Fix helper does not watch its config file, so the program then sends the
  helper the same `configFileChanged` message that the Mac Mouse Fix settings window sends.
  The helper reloads within a fraction of a second.
- When another app comes to the front, the game quits, or the agent is stopped, it writes
  the old value back and notifies the helper again. If you changed Smoothness yourself in
  the meantime, your value is kept.

## Customize

Everything is in `main.swift`. Run `./install.sh` after a change.

- **Other launchers or other games:** edit `isGame(_:)`. Launchers that run Minecraft with a
  system Java (Prism Launcher, for example) may have a path without `minecraft` in it. To
  see which path your game runs from, start it and run `ps -axo comm | grep -i java`.
- **Bypass Mac Mouse Fix scrolling completely:** change the `overrides` list to
  `("General", "scrollKillSwitch", true as NSNumber)`. This is the same switch as
  *Enable for… → Scroll* in the Mac Mouse Fix menu bar item. It also drops Mac Mouse Fix's
  direction reversal, so the wheel follows the macOS *Natural scrolling* setting in-game.

## Caveats

- The `configFileChanged` message and the config keys are internal details of Mac Mouse
  Fix 3.1.0. A future Mac Mouse Fix update may change them and break this.
- This project is not affiliated with Mac Mouse Fix. It contains no Mac Mouse Fix code.

## License

[MIT](LICENSE)

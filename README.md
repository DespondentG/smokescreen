<p align="center">
  <img src="assets/icon.png" width="160" alt="SmokeScreen icon">
</p>

<h1 align="center">SmokeScreen</h1>

<p align="center">
  Mirror and control your Android phone from your Mac in one click, wirelessly,
  while the phone's own screen stays dark.
</p>

---

SmokeScreen is a small macOS app built on [scrcpy](https://github.com/Genymobile/scrcpy).
You open it like any other app and your phone appears in a window on your Mac,
ready to use with your mouse and keyboard.

It was built around a Galaxy Z Fold5, but works with any Android phone.

## Features

- **One click.** Open SmokeScreen from Spotlight or the Dock and it finds your phone and starts mirroring.
- **Wireless.** Finds the phone through Android's Wireless debugging, then switches it to the fixed Wi-Fi port 5555. Until the phone restarts, opening SmokeScreen connects in about a second, with no searching. Falls back to USB.
- **Phone screen stays dark.** The phone's display is off while you use it from the Mac. Closing the window turns the phone off and locks it.
- **Fills your Mac's screen.** While mirroring, the phone lays itself out in the exact shape of your Mac's full-screen area (below the notch). Full screen fills edge to edge without stretching. This works even when a foldable is folded.
- **Your Mac keyboard is a real keyboard.** The phone sees it as a physical keyboard (scrcpy's UHID mode), so the on-screen keyboard stays out of the way.
- **Leaves your phone as it found it.** When the window closes, the phone's screen size, keyboard setting, and screen timeout are restored. If Wi-Fi drops, it keeps retrying for 10 minutes.

## Requirements

- macOS (Apple silicon or Intel) with [Homebrew](https://brew.sh)
- An Android phone with Developer options enabled
- The phone and the Mac on the same Wi-Fi network

```bash
brew install scrcpy
brew install --cask android-platform-tools
```

## Install

```bash
git clone https://github.com/DespondentG/smokescreen.git
cd smokescreen
./build.sh
```

This builds `SmokeScreen.app` into `~/Applications`. Open it with Spotlight (Cmd+Space, then type "SmokeScreen").

## First-time phone setup

1. **Turn on Developer options:** Settings → About phone → Software information → tap **Build number** 7 times.
2. **Turn on USB debugging** in Settings → Developer options.
3. **Plug the phone into the Mac once** and tap **Allow** (tick *Always allow from this computer*).
4. **Turn on Wireless debugging** in Developer options and allow it on your home Wi-Fi. SmokeScreen also does this for you whenever the cable is plugged in.
5. **Optional:** in Developer options → *Quick settings developer tiles*, turn on **Wireless debugging**. This gives you a one-tap button in the swipe-down menu.

The first time it runs, macOS may ask whether SmokeScreen can find devices on your local network. Click **Allow**.

## Everyday use

- **To start mirroring,** open SmokeScreen.
- **To stop,** close the window.
- **After the phone restarts,** Wireless debugging is off. Swipe down on the phone, tap **Wireless debugging**, then open SmokeScreen.

### Useful shortcuts in the window

| Shortcut | What it does |
| --- | --- |
| Right-click | Wake the phone (or Back when it's awake) |
| Cmd+F | Full screen |
| Cmd+O / Cmd+Shift+O | Phone screen off / on |
| Cmd+H | Home |
| Cmd+C, Cmd+V | Copy and paste between Mac and phone |
| Drag a file onto the window | Copy it to the phone |

## Configuration

These settings live at the top of [`src/smokescreen.sh`](src/smokescreen.sh). Rebuild with `./build.sh` after changing them.

| Setting | Default | Meaning |
| --- | --- | --- |
| `MIRROR_SIZE` | `auto` | Phone layout while mirrored. `auto` matches your Mac's full-screen area. Use e.g. `1812x2176` (Z Fold5 unfolded), or `""` for the phone's own size. |
| `SESSION_TIMEOUT_S` | `1800` | How long the phone stays awake while idle and mirrored, in seconds. |
| `SCRCPY_OPTS` | see file | Extra [scrcpy options](https://github.com/Genymobile/scrcpy/blob/master/doc/README.md). |

## Troubleshooting

- **The log** is at `~/Library/Logs/SmokeScreen.log`.
- **"Couldn't find your phone":** check that Wireless debugging is on and both devices are on the same Wi-Fi. Plugging in the cable once also works.
- **Phone on the same Wi-Fi but still not found:** turn the phone's Wi-Fi off and on. Samsung's Wi-Fi power saving can stop it answering other devices.
- **The PIN screen shows black:** Samsung blocks mirroring of the lock screen PIN entry. Unlock on the phone, or use Smart Lock / Extend Unlock trusted places at home.
- **The folded screen looks squashed after mirroring:** the reset didn't reach the phone. Open and close SmokeScreen once, or run `adb shell wm size reset`.

## Project layout

```
src/smokescreen.sh          launcher: connects, applies phone settings, starts scrcpy
src/SmokeScreen.applescript the app itself: runs the launcher, shows notifications
assets/make-icon.swift      draws the app icon (./build.sh --icon re-renders it)
assets/icon.png, .icns      the rendered icon
build.sh                    builds SmokeScreen.app
```

## Credits

The mirroring and control come from [scrcpy](https://github.com/Genymobile/scrcpy) by Genymobile.

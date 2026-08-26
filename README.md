# ChatGPT Linux Desktop Wrapper

A deliberately small Electron wrapper around the real **[chatgpt.com](https://chatgpt.com)** web app.

This is **not** a custom OpenAI API client and it does not reimplement ChatGPT. It gives the normal ChatGPT website its own Linux desktop window, persistent browser profile, stable X11 window identity, and normal desktop launcher.

> Unofficial community project. Not affiliated with or endorsed by OpenAI.

## Why I made this

I wanted the normal ChatGPT browser experience, but I also wanted ChatGPT to behave like a predictable Linux desktop application that my window manager and automation scripts could identify reliably.

The project came out of a few real Linux desktop annoyances I hit while using Linux Mint / Cinnamon / X11:

- **Chrome window identity is awkward for automation.** Normal Chrome windows, app-mode windows, and popup-style windows can all be difficult to distinguish cleanly with X11 tools when several Chrome windows are open.
- **Chrome/Cinnamon tiling and rendering got into a bad state in my testing.** I could reproduce a case where Chrome painted a window incorrectly or at roughly half-width even though X11 reported the top-level window geometry correctly. App mode, `--new-window`, popup windows, creation order, and `--disable-gpu` did not reliably cure it. Closing all Chrome windows reset the state.
- **The official ChatGPT Linux desktop app avoided being another Chrome window, but it was not a drop-in replacement for my browser workflow.** At the time I tested it, some behavior differed from the web app, including voice/Codex-related behavior that made it less useful for my day-to-day setup.
- **Window automation works much better with a stable application identity.** A dedicated `WM_CLASS` means Cinnamon/Muffin, `xdotool`, `wmctrl`, and layout scripts can target ChatGPT directly instead of guessing which Chrome window is which.

So the solution was intentionally boring: **wrap the real website in the thinnest desktop shell possible.**

## What it does

- Loads the real `https://chatgpt.com` site.
- Preserves a persistent Electron browser profile so login/session state survives restarts.
- Gives the window a stable X11 identity:

  ```text
  WM_CLASS(STRING) = "com.ejr.chatgpt", "com.ejr.chatgpt"
  ```

- Uses a normal framed/resizable window so native Cinnamon snapping and tiling work.
- Opens ordinary external links in the system browser.
- Keeps ChatGPT/OpenAI sign-in flows inside the wrapper where appropriate.
- Prevents duplicate wrapper instances and focuses the existing one instead.
- Installs into the current user's home directory.
- Does **not** require Node.js or npm on the target system.

## Tested baseline

Validated interactively on:

- Linux Mint 22.3
- Cinnamon
- X11
- Electron 44.0.0

Verified:

- ChatGPT loads normally.
- Login/session persists.
- Manual resizing works.
- Cinnamon native snapping/tiling works.
- `WM_CLASS` is stable as `com.ejr.chatgpt`.
- Cinnamon menu launch works without opening a terminal window.

Other Linux/X11 desktops may work, but Cinnamon/X11 is the primary tested target right now.

## Install

### One-file installer

```bash
chmod +x install-com.ejr.chatgpt-linux-x64-v0.4.0.run
./install-com.ejr.chatgpt-linux-x64-v0.4.0.run
```

The first run downloads the official Electron 44.0.0 Linux x64 runtime if it is not already cached beside the installer, verifies its exact SHA-256, then installs the application.

No Node.js/npm installation is required.

Installed locations:

```text
~/.local/opt/com.ejr.chatgpt/                         app + Electron runtime
~/.local/bin/ejr-chatgpt                              command-line launcher
~/.local/share/applications/com.ejr.chatgpt.desktop   desktop/menu entry
~/.local/share/icons/hicolor/scalable/apps/com.ejr.chatgpt.svg
~/.config/com.ejr.chatgpt/                           persistent profile/session
```

After installation, launch **ChatGPT (EJR)** from the application menu or run:

```bash
ejr-chatgpt
```

Running `ejr-chatgpt` directly from a shell is a normal foreground Unix command. A launcher script that wants detachment can simply background it.

### Installer options

```bash
./install-com.ejr.chatgpt-linux-x64-v0.4.0.run --no-launch
./install-com.ejr.chatgpt-linux-x64-v0.4.0.run --quiet
```

## Electron runtime verification

This release uses the official Electron **44.0.0** Linux x64 runtime:

```text
electron-v44.0.0-linux-x64.zip
```

Expected SHA-256:

```text
d65286d812719f2b4c1a1b806a80f288a1058c89c7b058dae1e03ab25e499446
```

If that verified ZIP is placed in `deps/`, the installer uses it locally. Otherwise the bootstrap installer downloads the official Electron GitHub release and verifies the checksum before installation.

## Build a fully offline installer

Place the verified runtime here:

```text
deps/electron-v44.0.0-linux-x64.zip
```

Then run:

```bash
./build-run-installer.sh
```

The resulting `.run` embeds the Electron runtime and can install without network access, Node.js, or npm.

## Project layout

```text
.
├── README.md
├── LICENSE
├── CHANGELOG.md
├── SHA256SUMS.txt
├── app
│   ├── main.js
│   └── package.json
├── installer
│   ├── install.sh
│   └── com.ejr.chatgpt.svg
├── build-run-installer.sh
├── install-com.ejr.chatgpt-linux-x64-v0.4.0.run
├── deps
└── dist
```

## Window-manager integration

The stable class is:

```text
com.ejr.chatgpt
```

Examples:

```bash
xprop WM_CLASS
xdotool search --class com.ejr.chatgpt
wmctrl -lx | grep com.ejr.chatgpt
```

A layout script can launch the app, wait for `WM_CLASS=com.ejr.chatgpt`, and then let the desktop window manager perform the actual workspace move or native tile/snap action.

The wrapper intentionally does **not** hard-code a workspace layout or screen geometry.

## Security model

The wrapper keeps Electron's normal isolation protections enabled:

```text
nodeIntegration: false
contextIsolation: true
sandbox: true
webSecurity: true
```

It does not bypass ChatGPT authentication and does not intentionally print, export, or copy login cookies or tokens.

The persistent browser session is stored in Electron's user-data area outside the application install directory, so reinstalling the wrapper does not intentionally wipe the login session.

## What this intentionally does not do

- No OpenAI API client.
- No replacement ChatGPT UI.
- No authentication bypass.
- No custom token/cookie management.
- No tray/updater framework around a simple web wrapper.
- No forced window geometry.

The point is to keep the wrapper thin.

## Development

The end-user installer includes Electron, so users do not need Node/npm. For source development you can install Electron locally and run the app normally:

```bash
npm install --save-dev electron@44.0.0
npm start
```

## License

The wrapper source is released under the MIT License. Electron and ChatGPT/OpenAI services remain subject to their own licenses and terms.

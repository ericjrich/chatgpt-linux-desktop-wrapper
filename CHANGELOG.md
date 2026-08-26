# Changelog

## 0.4.0 - 2026-08-26

- Added the `npm start` development script documented in the README.

- First public-installable baseline.
- Loads the real `chatgpt.com` web application.
- Persistent Electron session/profile.
- Stable X11 `WM_CLASS` of `com.ejr.chatgpt`.
- X11 selected for predictable Cinnamon targeting and tiling.
- Removed artificial minimum window dimensions after they were found to prevent Cinnamon native snapping/tiling.
- User-local installer with launcher, desktop entry, and icon.
- No Node.js/npm required for end users.
- Official Electron 44.0.0 runtime download with fixed SHA-256 verification.
- Supports cached runtime and building a fully offline one-file installer.

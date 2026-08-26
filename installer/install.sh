#!/usr/bin/env bash
set -Eeuo pipefail

APP_ID="com.ejr.chatgpt"
APP_NAME="ChatGPT (EJR)"
APP_VERSION="0.4.0"
ELECTRON_VERSION="44.0.0"
ELECTRON_ZIP="electron-v${ELECTRON_VERSION}-linux-x64.zip"
ELECTRON_URL="https://github.com/electron/electron/releases/download/v${ELECTRON_VERSION}/${ELECTRON_ZIP}"
ELECTRON_SHA256="d65286d812719f2b4c1a1b806a80f288a1058c89c7b058dae1e03ab25e499446"

INSTALL_ROOT="${HOME}/.local/opt/${APP_ID}"
BIN_DIR="${HOME}/.local/bin"
BIN_PATH="${BIN_DIR}/ejr-chatgpt"
DESKTOP_DIR="${HOME}/.local/share/applications"
DESKTOP_PATH="${DESKTOP_DIR}/${APP_ID}.desktop"
ICON_DIR="${HOME}/.local/share/icons/hicolor/scalable/apps"
ICON_PATH="${ICON_DIR}/${APP_ID}.svg"
CACHE_DIR="${HOME}/.cache/${APP_ID}"

NO_LAUNCH=0
QUIET=0
for arg in "$@"; do
  case "$arg" in
    --no-launch) NO_LAUNCH=1 ;;
    --quiet) QUIET=1 ;;
    --help|-h)
      cat <<USAGE
${APP_NAME} installer v${APP_VERSION}

Usage: $(basename "$0") [--no-launch] [--quiet]

Installs a user-local, terminal-free ChatGPT Electron wrapper.
No Node.js/npm installation is required.
USAGE
      exit 0
      ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

say() { (( QUIET )) || printf '%s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[[ "$(uname -s)" == "Linux" ]] || die "This package is for Linux."
case "$(uname -m)" in
  x86_64|amd64) ;;
  *) die "This package currently supports Linux x86_64 only." ;;
esac

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
PACKAGE_DIR="${EJR_PACKAGE_DIR:-$SCRIPT_DIR}"
APP_SOURCE="${SCRIPT_DIR}/app"
ICON_SOURCE="${SCRIPT_DIR}/com.ejr.chatgpt.svg"

# Source-tree mode stores app one directory above installer/.
if [[ ! -f "$APP_SOURCE/main.js" && -f "${SCRIPT_DIR}/../app/main.js" ]]; then
  APP_SOURCE="$(cd "${SCRIPT_DIR}/../app" && pwd -P)"
fi
if [[ ! -f "$ICON_SOURCE" && -f "${SCRIPT_DIR}/com.ejr.chatgpt.svg" ]]; then
  ICON_SOURCE="${SCRIPT_DIR}/com.ejr.chatgpt.svg"
fi

[[ -f "$APP_SOURCE/main.js" ]] || die "App source is missing: $APP_SOURCE/main.js"
[[ -f "$APP_SOURCE/package.json" ]] || die "App package.json is missing."
[[ -f "$ICON_SOURCE" ]] || die "App icon is missing."

mkdir -p "$CACHE_DIR"

find_runtime_zip() {
  local c
  for c in \
    "${PACKAGE_DIR}/deps/${ELECTRON_ZIP}" \
    "${PACKAGE_DIR}/${ELECTRON_ZIP}" \
    "${SCRIPT_DIR}/../deps/${ELECTRON_ZIP}" \
    "${SCRIPT_DIR}/../../deps/${ELECTRON_ZIP}" \
    "${SCRIPT_DIR}/deps/${ELECTRON_ZIP}" \
    "${CACHE_DIR}/${ELECTRON_ZIP}"; do
    [[ -f "$c" ]] && { printf '%s\n' "$c"; return 0; }
  done
  return 1
}

verify_runtime() {
  local f="$1" got
  got="$(sha256sum "$f" | awk '{print $1}')"
  [[ "$got" == "$ELECTRON_SHA256" ]]
}

download_runtime() {
  local target_dir target part

  if [[ -d "$PACKAGE_DIR" && -w "$PACKAGE_DIR" ]]; then
    target_dir="${PACKAGE_DIR}/deps"
    mkdir -p "$target_dir" 2>/dev/null || target_dir="$CACHE_DIR"
  else
    target_dir="$CACHE_DIR"
  fi
  [[ -w "$target_dir" ]] || target_dir="$CACHE_DIR"
  mkdir -p "$target_dir"

  target="${target_dir}/${ELECTRON_ZIP}"
  part="${target}.part"
  rm -f "$part"

  say "Electron ${ELECTRON_VERSION} runtime is not cached." >&2
  say "Downloading official runtime..." >&2

  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 --connect-timeout 20 --progress-bar "$ELECTRON_URL" -o "$part"
  elif command -v wget >/dev/null 2>&1; then
    wget --tries=3 -O "$part" "$ELECTRON_URL"
  elif command -v python3 >/dev/null 2>&1; then
    python3 - "$ELECTRON_URL" "$part" <<'PY'
import sys, urllib.request
url, out = sys.argv[1:3]
with urllib.request.urlopen(url, timeout=60) as r, open(out, 'wb') as f:
    while True:
        chunk = r.read(1024 * 1024)
        if not chunk:
            break
        f.write(chunk)
PY
  else
    die "Need curl, wget, or python3 to download the Electron runtime."
  fi

  verify_runtime "$part" || { rm -f "$part"; die "Downloaded Electron SHA-256 did not match the official release."; }
  mv -f "$part" "$target"
  printf '%s\n' "$target"
}

RUNTIME_ZIP=""
if RUNTIME_ZIP="$(find_runtime_zip)"; then
  say "Found cached Electron runtime: $RUNTIME_ZIP"
  if ! verify_runtime "$RUNTIME_ZIP"; then
    say "Cached runtime failed SHA-256 verification; ignoring it."
    RUNTIME_ZIP=""
  fi
fi

if [[ -z "$RUNTIME_ZIP" ]]; then
  RUNTIME_ZIP="$(download_runtime)"
fi
verify_runtime "$RUNTIME_ZIP" || die "Electron runtime verification failed."
say "Electron runtime SHA-256 verified."

STAGE="${INSTALL_ROOT}.stage.$$"
PREV="${INSTALL_ROOT}.previous.$$"
cleanup() { rm -rf "$STAGE"; }
trap cleanup EXIT
rm -rf "$STAGE" "$PREV"
mkdir -p "$STAGE"

say "Installing ${APP_NAME}..."
if command -v unzip >/dev/null 2>&1; then
  unzip -q "$RUNTIME_ZIP" -d "$STAGE"
elif command -v python3 >/dev/null 2>&1; then
  python3 - "$RUNTIME_ZIP" "$STAGE" <<'PY'
import sys, zipfile
z, out = sys.argv[1:3]
with zipfile.ZipFile(z) as f:
    f.extractall(out)
PY
else
  die "Need unzip or python3 to extract the Electron runtime."
fi

[[ -x "$STAGE/electron" ]] || chmod +x "$STAGE/electron" 2>/dev/null || true
[[ -x "$STAGE/electron" ]] || die "Electron executable was not extracted correctly."
mkdir -p "$STAGE/resources/app"
cp -a "$APP_SOURCE/." "$STAGE/resources/app/"
cp -f "$ICON_SOURCE" "$STAGE/${APP_ID}.svg"
printf '%s\n' "$APP_VERSION" > "$STAGE/EJR_APP_VERSION"
printf '%s\n' "$ELECTRON_VERSION" > "$STAGE/ELECTRON_VERSION"

mkdir -p "$(dirname "$INSTALL_ROOT")" "$BIN_DIR" "$DESKTOP_DIR" "$ICON_DIR"
if [[ -d "$INSTALL_ROOT" ]]; then
  mv "$INSTALL_ROOT" "$PREV"
fi
if ! mv "$STAGE" "$INSTALL_ROOT"; then
  [[ -d "$PREV" ]] && mv "$PREV" "$INSTALL_ROOT"
  die "Could not promote staged installation."
fi

cat > "$BIN_PATH" <<EOF_LAUNCH
#!/usr/bin/env bash
set -e
APP_ROOT="\${HOME}/.local/opt/${APP_ID}"
exec "\${APP_ROOT}/electron" "\$@"
EOF_LAUNCH
chmod 0755 "$BIN_PATH"

cp -f "$ICON_SOURCE" "$ICON_PATH"

cat > "$DESKTOP_PATH" <<EOF_DESKTOP
[Desktop Entry]
Type=Application
Version=1.0
Name=${APP_NAME}
GenericName=ChatGPT
Comment=Lightweight desktop wrapper for chatgpt.com
Exec=${BIN_PATH}
TryExec=${BIN_PATH}
Icon=${APP_ID}
Terminal=false
Categories=Network;Utility;
StartupNotify=true
StartupWMClass=${APP_ID}
EOF_DESKTOP
chmod 0644 "$DESKTOP_PATH"

command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$DESKTOP_DIR" >/dev/null 2>&1 || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" >/dev/null 2>&1 || true

# Verify the install before deleting the prior version.
[[ -x "$INSTALL_ROOT/electron" ]] || die "Installed Electron executable is missing."
[[ -f "$INSTALL_ROOT/resources/app/main.js" ]] || die "Installed main.js is missing."
[[ -x "$BIN_PATH" ]] || die "Launcher is missing."
[[ -f "$DESKTOP_PATH" ]] || die "Desktop entry is missing."
grep -q '^StartupWMClass=com.ejr.chatgpt$' "$DESKTOP_PATH" || die "Desktop WM_CLASS identity is wrong."

rm -rf "$PREV"
trap - EXIT

say ""
say "Installed successfully."
say "  App:      $INSTALL_ROOT"
say "  Command:  $BIN_PATH"
say "  Menu:     $APP_NAME"
say "  WM_CLASS: $APP_ID"
say "  Session:  preserved separately under Electron user data"

if (( ! NO_LAUNCH )); then
  say "Launching ${APP_NAME}..."
  nohup "$BIN_PATH" >/dev/null 2>&1 &
fi

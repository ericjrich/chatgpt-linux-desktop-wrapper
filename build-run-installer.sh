#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
OUT="${ROOT}/install-com.ejr.chatgpt-linux-x64-v0.4.0.run"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/payload"

cp -a "$ROOT/app" "$WORK/payload/app"
cp -a "$ROOT/installer/install.sh" "$WORK/payload/install.sh"
cp -a "$ROOT/installer/com.ejr.chatgpt.svg" "$WORK/payload/com.ejr.chatgpt.svg"

RUNTIME="${ROOT}/deps/electron-v44.0.0-linux-x64.zip"
EXPECTED="d65286d812719f2b4c1a1b806a80f288a1058c89c7b058dae1e03ab25e499446"
if [[ -f "$RUNTIME" ]]; then
  GOT="$(sha256sum "$RUNTIME" | awk '{print $1}')"
  [[ "$GOT" == "$EXPECTED" ]] || { echo "Runtime ZIP SHA-256 mismatch; refusing to embed." >&2; exit 1; }
  mkdir -p "$WORK/payload/deps"
  cp -a "$RUNTIME" "$WORK/payload/deps/"
fi

mkdir -p "${ROOT}/dist"
cat > "$OUT" <<'HEADER'
#!/usr/bin/env bash
set -Eeuo pipefail
SELF="$(readlink -f "$0")"
SELF_DIR="$(dirname "$SELF")"
TMP="$(mktemp -d)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT
LINE="$(awk '/^__EJR_ARCHIVE_BELOW__$/ { print NR + 1; exit }' "$SELF")"
[[ -n "$LINE" ]] || { echo "Installer payload marker not found." >&2; exit 1; }
tail -n +"$LINE" "$SELF" | tar -xzf - -C "$TMP"
export EJR_PACKAGE_DIR="$SELF_DIR"
set +e
"$TMP/payload/install.sh" "$@"
RC=$?
set -e
cleanup
trap - EXIT
exit "$RC"
__EJR_ARCHIVE_BELOW__
HEADER

tar -C "$WORK" -czf - payload >> "$OUT"
chmod 0755 "$OUT"
cp -f "$OUT" "${ROOT}/dist/$(basename "$OUT")"

echo "Built: $OUT"
if [[ -f "$RUNTIME" ]]; then
  echo "Mode: fully offline (Electron runtime embedded)"
else
  echo "Mode: bootstrap (downloads + verifies Electron on first install)"
fi
# Refresh the public checksum manifest after every build. The root installer may
# be bootstrap-sized or fully offline depending on whether deps/ contains the
# verified Electron runtime. SHA256SUMS must match whichever artifact is present.
(
  cd "$ROOT"
  sha256sum \
    .gitignore \
    CHANGELOG.md \
    LICENSE \
    README.md \
    app/main.js \
    app/package.json \
    build-run-installer.sh \
    deps/.gitkeep \
    dist/.gitkeep \
    "dist/$(basename "$OUT")" \
    "$(basename "$OUT")" \
    installer/com.ejr.chatgpt.svg \
    installer/install.sh \
    > SHA256SUMS.txt
)
sha256sum "$OUT"

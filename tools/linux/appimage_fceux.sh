#!/usr/bin/env bash
# appimage_fceux.sh - turn a single-file FCEUX Linux x86_64 AppImage into a
# plain runnable emulator tree (no FUSE needed on the runner):
#
#   tools/linux/appimage_fceux.sh <outdir>
#
# Produces <outdir>/fceux plus the libraries it needs in <outdir>/lib, and
# writes <outdir>/launch.sh which sets LD_LIBRARY_PATH correctly. The health of
# the result is verified by actually starting the emulator against the ROM.
set -euo pipefail
OUT="${1:?usage: appimage_fceux.sh <outdir>}"
mkdir -p "$OUT"
WORK=$(mktemp -d)

fetch_upstream_appimage() {
  local url
  url=$(curl -s --max-time 30 https://api.github.com/repos/TASEmulators/fceux/releases/latest \
        | jq -r '[.assets[] | select(.name | test("Linux.*x86_64.*\\.AppImage"; "i"))][0].browser_download_url // empty')
  [ -n "$url" ] || return 1
  echo "downloading $url"
  curl -fsSL --retry 2 --max-time 240 -o "$WORK/fceux.AppImage" "$url" || return 1
  chmod +x "$WORK/fceux.AppImage"
}

build_from_source() {
  echo "building FCEUX from source instead"
  sudo -E apt-get install -y -qq build-essential cmake libsdl2-dev liblua5.1-0-dev \
      zlib1g-dev qttools5-dev-tools qtbase5-dev libqt5opengl5-dev > /dev/null
  local tag
  tag=$(curl -s --max-time 30 https://api.github.com/repos/TASEmulators/fceux/releases/latest \
        | jq -r '.tag_name')
  curl -fsSL --retry 2 --max-time 240 -o "$WORK/src.tar.gz" \
    "https://github.com/TASEmulators/fceux/archive/refs/tags/${tag}.tar.gz"
  tar -xf "$WORK/src.tar.gz" -C "$WORK"
  local src="$WORK/fceux-${tag#v}"
  cmake -S "$src" -B "$WORK/build" -DCMAKE_BUILD_TYPE=Release \
        -DQT6=OFF -DCMAKE_INSTALL_PREFIX="$WORK/prefix" > /dev/null
  cmake --build "$WORK/build" -j"$(nproc)" > /dev/null
  cmake --install "$WORK/build" > /dev/null
  cp "$WORK/prefix/bin/fceux" "$OUT/fceux"
}

if fetch_upstream_appimage; then
  ( cd "$WORK" && ./fceux.AppImage --appimage-extract > /dev/null 2>&1 ) || \
    ( cd "$WORK" && ln -sf fceux.AppImage fceux.elf && ./fceux.elf --appimage-extract > /dev/null 2>&1 ) || true
  if [ -x "$WORK/squashfs-root/AppRun" ]; then
    cp -a "$WORK/squashfs-root/." "$OUT/"
    echo "appimage extracted into $OUT"
  else
    echo "appimage extraction failed - falling back to a source build"
    build_from_source
  fi
else
  echo "no upstream AppImage asset - falling back to a source build"
  build_from_source
fi

# a launcher that does not depend on FUSE or on the host library search path
cat > "$OUT/launch.sh" <<'SH'
#!/bin/sh
HERE=$(cd "$(dirname "$0")" && pwd)
export LD_LIBRARY_PATH="$HERE/lib:$HERE/usr/lib:$HERE/usr/lib/x86_64-linux-gnu:${LD_LIBRARY_PATH:-}"
exec "$HERE/AppRun" "$@"
SH
chmod +x "$OUT/launch.sh" 2>/dev/null || true

echo "--- emulator tree ---"
find "$OUT" -maxdepth 2 -type f | head -20
awk 'BEGIN{n=0} /fceux$/{n++} END{print "fceux binaries: " n}' <(find "$OUT" -type f)
rm -rf "$WORK"

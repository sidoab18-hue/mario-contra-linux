#!/usr/bin/env bash
# ============================================================================
# pack.sh - builds every Linux artefact inside the runner:
#   1. unpacked tree      dist/portable/{run.sh,rom,emulator,docs}
#   2. tarball           dist/mario-contra-<ver>-linux-x86_64.tar.gz
#   3. Debian package    dist/mario-contra_<ver>_amd64.deb   (dpkg-deb)
#   4. AppDir + AppImage dist/AppDir, dist/mario-contra-<ver>-x86_64.AppImage
#   5. verification.json  sha256 of every packaged file
# Nothing is pre-archived in the repository: every bundle is generated from
# the separate units (rom / emulator / launcher / desktop files).
# ============================================================================
set -euo pipefail
VER="${MC_VERSION:-0.1.0}"
ROM="${ROM:-rom/mario-contra.nes}"
EMU_SRC="${EMU_SRC:-/opt/fceux-dist/launch.sh}"
# the emulator may be a wrapper script (unpacked AppImage): it needs its own tree
EMU_HOME="${EMU_HOME:-$(dirname "$EMU_SRC")}"
DIST=dist
PKG=mario-contra

rm -rf "$DIST"
mkdir -p "$DIST/portable/rom" "$DIST/portable/emulator" "$DIST/portable/docs"

python3 tools/linux/verify_rom.py "$ROM"

cp "$ROM" "$DIST/portable/rom/mario-contra.nes"
cp packaging/linux/run.sh "$DIST/portable/run.sh"
chmod +x "$DIST/portable/run.sh"
cp README.md "$DIST/portable/docs/README.md"
if [ ! -x "$EMU_SRC" ]; then
  echo "FATAL: emulator $EMU_SRC not found - the package would be unplayable" >&2
  exit 1
fi
# ship the whole emulator tree (binary + its private libraries) so the bundle
# runs on a machine without FCEUX installed; the launcher in the tree finds
# the real binary through emulator/launch.sh
mkdir -p "$DIST/portable/emulator"
if [ -d "$EMU_HOME/usr" ] || [ -x "$EMU_HOME/AppRun" ]; then
  cp -a "$EMU_HOME/." "$DIST/portable/emulator/"
  # a stable entry point: launch.sh is produced by appimage_fceux.sh
  if [ -f "$DIST/portable/emulator/launch.sh" ]; then
    cp "$DIST/portable/emulator/launch.sh" "$DIST/portable/emulator/fceux"
    chmod +x "$DIST/portable/emulator/fceux"
  fi
else
  cp "$EMU_SRC" "$DIST/portable/emulator/fceux"
  for lib in $(ldd "$EMU_SRC" | awk '/=>/ {print $3}' | grep -v '/lib/x86_64-linux-gnu/' || true); do
    mkdir -p "$DIST/portable/emulator/lib"
    cp "$lib" "$DIST/portable/emulator/lib/" 2>/dev/null || true
  done
fi
du -sh "$DIST/portable/emulator"

# ---------- tarball ----------
tar -C "$DIST/portable" -czf "$DIST/${PKG}-${VER}-linux-x86_64.tar.gz" .

# ---------- debian ----------
DEB="$DIST/debroot"
mkdir -p "$DEB/DEBIAN" "$DEB/opt/$PKG" "$DEB/usr/bin" "$DEB/usr/share/applications" \
         "$DEB/usr/share/icons/hicolor/128x128/apps" "$DEB/usr/share/doc/$PKG"
cp -r "$DIST/portable/." "$DEB/opt/$PKG/"
ln -sf "/opt/$PKG/run.sh" "$DEB/usr/bin/mario-contra-run"
cp packaging/linux/mario-contra.desktop "$DEB/usr/share/applications/"
cp packaging/linux/debian/postinst "$DEB/DEBIAN/postinst"
chmod 0755 "$DEB/DEBIAN/postinst"
if [ -f assets/icon.png ]; then
  cp assets/icon.png "$DEB/usr/share/icons/hicolor/128x128/apps/mario-contra.png"
fi
sed "s/__VERSION__/${VER}/" packaging/linux/debian/control > "$DEB/DEBIAN/control"
( cd "$DEB" && find opt usr -type f -exec md5sum {} \; > DEBIAN/md5sums )
INSTALLED_KB=$(du -sk "$DEB" | awk '{print $1}')
echo "Installed-Size: $INSTALLED_KB" >> "$DEB/DEBIAN/control"
dpkg-deb --build --root-owner-group "$DEB" "$DIST/${PKG}_${VER}_amd64.deb"
rm -rf "$DEB"

# ---------- AppDir + AppImage ----------
APPDIR="$DIST/AppDir"
mkdir -p "$APPDIR/usr/bin" "$APPDIR/usr/share/applications" "$APPDIR/usr/share/icons/hicolor/128x128/apps"
cp -r "$DIST/portable/." "$APPDIR/usr/bin/"
cp packaging/linux/AppRun "$APPDIR/AppRun"; chmod +x "$APPDIR/AppRun"
cp packaging/linux/mario-contra.desktop "$APPDIR/"
if [ -f assets/icon.png ]; then
  cp assets/icon.png "$APPDIR/mario-contra.png"
  cp assets/icon.png "$APPDIR/usr/share/icons/hicolor/128x128/apps/mario-contra.png"
fi
if command -v appimagetool >/dev/null 2>&1; then
  ARCH=x86_64 appimagetool --no-appstream "$APPDIR" "$DIST/${PKG}-${VER}-x86_64.AppImage" || \
    echo "appimagetool failed - AppDir is still shipped"
else
  echo "appimagetool not available - AppDir shipped (it is a valid AppImage tree)"
fi

# ---------- verification ----------
python3 - "$DIST" "$VER" <<'PY'
import hashlib, json, os, sys
dist, ver = sys.argv[1], sys.argv[2]
files = []
for root, dirs, names in os.walk(dist):
    for n in sorted(names):
        p = os.path.join(root, n)
        rel = os.path.relpath(p, dist)
        if rel == 'verification.json':
            continue
        files.append({'path': rel, 'bytes': os.path.getsize(p),
                      'sha256': hashlib.sha256(open(p, 'rb').read()).hexdigest()})
json.dump({'product': 'mario-contra', 'platform': 'linux-x86_64', 'version': ver,
           'formats': ['portable-tree', 'tar.gz', 'deb', 'AppDir/AppImage'],
           'files': files}, open(os.path.join(dist, 'verification.json'), 'w'), indent=1)
print(f'verification.json: {len(files)} files hashed')
PY
ls -l "$DIST"

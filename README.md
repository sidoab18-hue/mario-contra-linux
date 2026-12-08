# mario-contra-linux

Linux packaging for the **mario-contra** NES core (`sidoab18-hue/mario-contra`).

Everything runs in GitHub Actions on `ubuntu-24.04`: the ROM is pulled from the
core repo, verified against the ROM contract, then packaged for Linux in the
formats that matter — an AppImage-ready tree, a Debian package, a tarball and a
plain unpacked directory. No build step touches a user machine.

## Artefacts

| artefact | content |
|---|---|
| `dist/mario-contra_<ver>_amd64.deb` | Debian/Ubuntu package (built with `dpkg-deb`) |
| `dist/mario-contra-<ver>-linux-x86_64.tar.gz` | portable tree |
| `dist/AppDir/` | AppImage-ready directory (AppRun, .desktop, icons, payload) |
| `dist/mario-contra-<ver>-x86_64.AppImage` | built when `appimagetool` is available |
| `dist/verification.json` | ROM contract + sha256 of every packaged file |

## Layout

```
packaging/linux/mario-contra.desktop      desktop entry
packaging/linux/AppRun                    AppImage entry point
packaging/linux/debian/control            package metadata
packaging/linux/debian/postinst           post-install hook
packaging/linux/run.sh                    portable launcher
tools/linux/pack.sh                       builds deb / tarball / AppDir / AppImage
tools/linux/verify_rom.py                 ROM contract gate
tools/fetch_rom.py                        pulls the ROM from the core repository
```

## CI

`.github/workflows/linux-build.yml`:
checkout → fetch ROM → verify → `pack.sh` → smoke-run the emulator headless
(Xvfb) → publish artefacts. The smoke run proves the packaged binary + ROM
actually boot before anything is published.

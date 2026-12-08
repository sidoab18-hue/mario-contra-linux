#!/usr/bin/env bash
# portable launcher: finds the emulator next to this script and boots the ROM
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROM="$HERE/rom/mario-contra.nes"
EMU="$HERE/emulator/fceux"
[ -x "$EMU" ] || { echo "mario-contra: emulator missing in $HERE/emulator"; exit 1; }
[ -f "$ROM" ] || { echo "mario-contra: rom missing at $ROM"; exit 1; }
exec "$EMU" "$ROM" "$@"  # emulator/fceux may be the unpacked-AppImage launcher

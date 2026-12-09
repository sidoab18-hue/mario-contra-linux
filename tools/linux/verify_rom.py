#!/usr/bin/env python3
"""
verify_rom.py - Linux side ROM contract gate.

Identical contract to the core repo:
  file = 16 + 32768 (PRG) + 8192 (CHR) = 40976 bytes, mapper 0, 8x8 2bpp CHR.
Writes verification.json and exits non-zero on mismatch so the Gradle step
never packages an invalid ROM.
"""
import hashlib
import json
import sys

EXPECTED_SIZE = 40976


def verify(path):
    data = open(path, 'rb').read()
    rep = {'file': path, 'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()}
    errs = []
    if len(data) != EXPECTED_SIZE:
        errs.append(f'size {len(data)} != {EXPECTED_SIZE}')
    if data[:4] != b'NES\x1a':
        errs.append('bad iNES magic')
    else:
        rep['prg_banks'] = data[4]
        rep['chr_banks'] = data[5]
        rep['mapper'] = (data[6] >> 4) | (data[7] & 0xF0)
        if data[4] * 16384 != 32768:
            errs.append('PRG is not 32768 bytes (NROM-256)')
        if data[5] * 8192 != 8192:
            errs.append('CHR is not 8192 bytes')
        if rep['mapper'] != 0:
            errs.append('mapper is not NROM (0)')
        prg = data[16:16 + 32768]
        rep['vectors'] = {'nmi': prg[-6] | (prg[-5] << 8),
                          'reset': prg[-4] | (prg[-3] << 8),
                          'irq': prg[-2] | (prg[-1] << 8)}
    rep['errors'] = errs
    json.dump(rep, open('verification.json', 'w'), indent=1)
    print(json.dumps(rep, indent=1))
    return 0 if not errs else 1


if __name__ == '__main__':
    sys.exit(verify(sys.argv[1] if len(sys.argv) > 1 else 'rom/mario-contra.nes'))

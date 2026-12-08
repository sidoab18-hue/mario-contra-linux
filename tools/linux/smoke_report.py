#!/usr/bin/env python3
"""smoke_report.py - assert that the packaged emulator actually ran the ROM."""
import json, os, sys
path = os.environ.get('MC_SMOKE_REPORT', 'smoke_report.txt')
kv = {}
if os.path.exists(path):
    for line in open(path):
        if '=' in line:
            k, v = line.strip().split('=', 1)
            kv[k] = v
ok = kv.get('ok') == 'true'
print(json.dumps({'report': path, 'values': kv, 'ok': ok}, indent=1))
sys.exit(0 if ok else 1)

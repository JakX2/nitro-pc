#!/usr/bin/env python3
"""Recreate the deterministic retail discovery cache for the expanded hook build."""
import argparse
import hashlib
import json
from pathlib import Path
from wiikit.dol import Image
from fast_discover import discover

RETAIL_SHA = '5c5dc9726bf1ed9bf98e97f9aa767d0a7ee29df85afef530c45079250bc3f98f'
CACHE_SHA = 'f86ba69288ca212cd332f650ea44e7eca580457c028f2728c65eafaf53b7c45c'

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('dol', type=Path)
    p.add_argument('output', type=Path)
    a = p.parse_args()
    if a.output.exists():
        p.error('output already exists')
    if hashlib.sha256(a.dol.read_bytes()).hexdigest() != RETAIL_SHA:
        p.error('unexpected retail executable')
    units, inner = discover(Image(str(a.dol)))
    raw = json.dumps({'units': units, 'inner': sorted(inner)}).encode('utf-8')
    if hashlib.sha256(raw).hexdigest() != CACHE_SHA:
        p.error('discovery differs from tested retail baseline')
    a.output.write_bytes(raw)
    print(f'cache verified: {len(units)} units, {len(inner)} inner entries')

if __name__ == '__main__':
    main()

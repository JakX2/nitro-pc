#!/usr/bin/env python3
"""Inspect an owner-supplied Wii DOL without writing or exporting game data."""
import argparse
import hashlib
import json
from pathlib import Path
import struct


def inspect(blob):
    if len(blob) < 0x100:
        raise ValueError('truncated DOL header')
    h = struct.unpack_from('>57I', blob)
    sections = []
    for i in range(18):
        offset, address, size = h[i], h[18+i], h[36+i]
        if not size:
            continue
        if offset < 0x100 or offset + size > len(blob) or address + size > 2**32:
            raise ValueError(f'invalid section {i}')
        kind = 'text' if i < 7 else 'data'
        if kind == 'text' and (address % 4 or size % 4):
            raise ValueError(f'unaligned text section {i}')
        sections.append(dict(kind=kind, index=i if i < 7 else i-7,
                             offset=offset, address=address, size=size))
    for key in ('offset', 'address'):
        ranges = sorted((s[key], s[key]+s['size']) for s in sections)
        if any(a[1] > b[0] for a, b in zip(ranges, ranges[1:])):
            raise ValueError(f'overlapping {key} ranges')
    text = [s for s in sections if s['kind'] == 'text']
    def in_text(addr):
        return addr % 4 == 0 and any(s['address'] <= addr < s['address']+s['size'] for s in text)
    if not in_text(h[56]):
        raise ValueError('entry outside executable sections')
    if h[54]+h[55] > 2**32:
        raise ValueError('invalid BSS range')
    calls = set()
    external = set()
    for s in text:
        code = memoryview(blob)[s['offset']:s['offset']+s['size']]
        for i, (word,) in enumerate(struct.iter_unpack('>I', code)):
            if word >> 26 != 18 or not word & 1:
                continue
            disp = word & 0x03fffffc
            if disp & 0x02000000:
                disp -= 0x04000000
            target = (disp + (0 if word & 2 else s['address']+4*i)) & 0xffffffff
            (calls if in_text(target) else external).add(target)
    return dict(sha256=hashlib.sha256(blob).hexdigest(), size=len(blob),
                entry=h[56], bss_address=h[54], bss_size=h[55], sections=sections,
                text_bytes=sum(s['size'] for s in text),
                direct_linked_branch_targets=len(calls),
                targets_outside_text=len(external))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('dol', type=Path)
    args = p.parse_args()
    try:
        print(json.dumps(inspect(args.dol.read_bytes()), indent=2))
    except (OSError, ValueError) as exc:
        p.exit(1, f'{exc}\n')


if __name__ == '__main__':
    main()

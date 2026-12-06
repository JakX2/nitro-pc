#!/usr/bin/env python3
"""Validate an extracted Wii disc's file paths and sizes against its FST."""
import argparse
import struct
from pathlib import Path


def inventory(fst):
    if len(fst) < 12:
        raise ValueError('truncated FST')
    root, parent, count = struct.unpack_from('>III', fst)
    if root != 0x01000000 or parent != 0 or count < 1 or 12 * count > len(fst):
        raise ValueError('invalid root')
    names = fst[count*12:]
    stack = [(count, Path())]
    for i in range(1, count):
        while stack and i >= stack[-1][0]:
            stack.pop()
        if not stack:
            raise ValueError('entry outside root')
        tag, offset, size = struct.unpack_from('>III', fst, i*12)
        kind, nameoff = tag >> 24, tag & 0xffffff
        end = names.find(b'\0', nameoff)
        if end < 0 or nameoff >= end:
            raise ValueError('invalid name')
        name = names[nameoff:end].decode('ascii')
        if name in ('.', '..') or any(c in name for c in '/\\:'):
            raise ValueError('unsafe path component')
        path = stack[-1][1] / name
        if kind == 1:
            if not i < size <= stack[-1][0]:
                raise ValueError('invalid directory extent')
            stack.append((size, path))
        elif kind == 0:
            yield path, offset*4, size
        else:
            raise ValueError('invalid entry type')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('disc', type=Path)
    p.add_argument('--list-missing', action='store_true')
    a = p.parse_args()
    count = total = present = present_bytes = wrong = 0
    try:
        for path, _, size in inventory((a.disc/'sys/fst.bin').read_bytes()):
            count += 1
            total += size
            local = a.disc/'files'/path
            if not local.is_file():
                if a.list_missing:
                    print(f'MISSING {size:12d} {path.as_posix()}')
            elif local.stat().st_size != size:
                wrong += 1
                print(f'SIZE_MISMATCH {path.as_posix()} expected={size} actual={local.stat().st_size}')
            else:
                present += 1
                present_bytes += size
    except (OSError, ValueError) as e:
        p.exit(2, f'{e}\n')
    print(f'present={present}/{count} matching_bytes={present_bytes}/{total} wrong_size={wrong} missing={count-present-wrong}')
    return 0 if present == count else 1


if __name__ == '__main__':
    raise SystemExit(main())

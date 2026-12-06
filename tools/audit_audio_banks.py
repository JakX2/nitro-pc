#!/usr/bin/env python3
"""Inventory Nitro ABKC header/class tables without treating their data as native code."""
import argparse
from collections import Counter
from pathlib import Path
import struct

VERSIONS = {0x01010202, 0x01010300}


def inspect_bank(b):
    if len(b) < 0x5c or b[:4] != b'ABKC':
        raise ValueError('not an ABKC header')
    def u32(off):
        return struct.unpack_from('>I', b, off)[0]
    version, count = u32(4), struct.unpack_from('>H', b, 10)[0]
    size, end, record = (u32(o) for o in (0x14, 0x18, 0x1c))
    if not (version in VERSIONS and size == len(b) and record == 0x5c and
            1 <= count <= 1024 and record < end <= size and end % 4 == 0):
        raise ValueError('unrecognized header or extent')
    offsets = []
    for _ in range(count):
        if record + 0x3c > end:
            raise ValueError('truncated class record')
        offsets.append(u32(record + 0x28))
        record += 0x3c + 4*(b[record+0x24] + b[record+0x27])
    if record > end or len(set(offsets)) != count or any(not record <= o < end or o % 4 for o in offsets):
        raise ValueError('unexpected class target layout')
    start, stop = u32(0x30), u32(0x34)
    if not end <= start <= size-4 or not start+4 <= stop <= size:
        raise ValueError('invalid function fixup extent')
    fixups = u32(start)
    if start+4+4*fixups != stop:
        raise ValueError('inconsistent function fixup count')
    offsets.sort()
    # This is only an instruction-pattern diagnostic, not a disassembler or
    # an assertion that the class targets point to executable machine code.
    regions_with_blr = sum(any(w == 0x4e800020 for (w,) in struct.iter_unpack('>I',b[a:z]))
                           for a,z in zip(offsets, offsets[1:]+[end]))
    return version, count, fixups, regions_with_blr


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('sound_dir', type=Path)
    args = p.parse_args()
    if not args.sound_dir.is_dir():
        p.error('sound directory not found')
    versions = Counter()
    banks = classes = fixups = blr = rejected = 0
    for path in sorted(args.sound_dir.rglob('*')):
        if not path.is_file() or path.suffix.lower() != '.abk':
            continue
        try:
            v,c,f,r = inspect_bank(path.read_bytes())
        except (OSError,ValueError,struct.error) as exc:
            rejected += 1
            print(f'REJECT {path.relative_to(args.sound_dir)}: {exc}')
            continue
        banks += 1; classes += c; fixups += f; blr += r
        versions[f'0x{v:08x}'] += 1
        print(f'{path.relative_to(args.sound_dir)} version=0x{v:08x} classes={c} fixups={f} blr_regions={r}')
    print(f'banks={banks} classes={classes} fixups={fixups} blr_regions={blr} rejected={rejected} versions={dict(versions)}')
    return 0 if banks and not rejected else 1

if __name__ == '__main__':
    raise SystemExit(main())

#!/usr/bin/env python3
"""Opt-in Nitro interrupt-order experiment against pinned WiiKit hw.cpp."""
import argparse
import hashlib
from pathlib import Path

SOURCE_SHA = 'c21ced7c9df61a16df6f329b1faf0104ae01564ae722b1889666cfc8385d8675'
OLD = '    if (vi_irq()) c |= PI_VI;'
NEW = '''    // Nitro experiment: let an already asserted, unmasked CP breakpoint
    // reach the SDK before a VI callback which waits for that breakpoint.
    static const bool cp_first = std::getenv("NITRO_CP_FIRST") != nullptr;
    bool defer_vi = cp_first && (c & pi_mask & 0x800u) &&
                    (gx_cp_read(0, 2) & 0x10u) &&
                    !((ld32(0x800000c4) | ld32(0x800000c8)) & 0x4000u);
    if (vi_irq() && !defer_vi) c |= PI_VI;'''

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('output', type=Path)
    a = p.parse_args()
    raw = a.source.read_bytes().replace(b'\r\n', b'\n')
    if hashlib.sha256(raw).hexdigest() != SOURCE_SHA:
        p.error('unexpected WiiKit hw.cpp revision')
    s = raw.decode('utf-8')
    if s.count(OLD) != 1 or a.output.exists():
        p.error('unexpected source or existing output')
    a.output.write_bytes((s.replace(OLD, NEW)).encode('utf-8'))

if __name__ == '__main__':
    main()

#!/usr/bin/env python3
"""Instrument the pinned retail 31-hook translation without changing guest state."""
import argparse
import hashlib
from pathlib import Path

FILES = {
    'recomp_066.cpp': ('f0f46b23cddce3c622b08b2dee94f1432e3286247f91c6231113b7fca12db84c', [
        ('void f_8022A200(PPCContext& c) {', '\n    std::fprintf(stderr,"nitro init completion path entered\\n");'),
        ('st8((c.r[13] + 0xFFFFD250u), (uint8_t)c.r[0]);', '\n    std::fprintf(stderr,"nitro init completion flag set\\n");'),
    ]),
    'recomp_080.cpp': ('f24565deea0c938636a802954f3bcf67d13dd4a9f5c94d2aca8c2e77b3608e5f', [
        ('L_8029F4B0:', '\n    { static uint32_t last=~0u; uint32_t cur=ld32(c.r[13]+0xffffd734u); if (cur!=last) { std::fprintf(stderr,"nitro warning stage=%u elapsed_ms=%u\\n",cur,c.r[31]);last=cur;} }'),
    ]),
}

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('generated', type=Path)
    p.add_argument('output', type=Path)
    a = p.parse_args()
    if a.output.exists():
        p.error('output directory must be new')
    outputs = {}
    for name, (digest, replacements) in FILES.items():
        raw = (a.generated / name).read_bytes()
        if hashlib.sha256(raw).hexdigest() != digest:
            p.error(f'unexpected generated source: {name}')
        source = raw.decode('utf-8')
        for anchor, added in replacements:
            if source.count(anchor) != 1:
                p.error(f'non-unique anchor: {name}')
            source = source.replace(anchor, anchor + added)
        outputs[name] = '#include <cstdio>\n' + source
    a.output.mkdir(parents=True)
    for name, source in outputs.items():
        (a.output / name).write_text(source, encoding='utf-8', newline='\n')

if __name__ == '__main__':
    main()

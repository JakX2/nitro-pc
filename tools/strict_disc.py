#!/usr/bin/env python3
"""Generate an opt-in strict disc reader from the pinned WiiKit source."""
import argparse
import hashlib
from pathlib import Path

SOURCE_SHA = 'fdc83c7a3cba297ac96b7ee994e68054473074c2f8a5781fff670bc304ab0287'
OLD = '''        if (!f) continue;
        _fseeki64(f, (int64_t)(a - it->off), SEEK_SET);
        size_t got = std::fread(out + (a - off), 1, (size_t)(b - a), f);
        (void)got;'''
NEW = '''        // Diagnostic mode: preserve zero-filled gaps, but reject a missing
        // or unreadable FST region instead of silently passing bogus assets.
        static const char* strict_env = std::getenv("WIIKIT_STRICT_DISC");
        const bool strict = strict_env && !std::strcmp(strict_env, "1");
        if (!f) {
            if (strict) rt_die("disc: missing file %s", it->path.c_str());
            continue;
        }
        if (_fseeki64(f, (int64_t)(a - it->off), SEEK_SET) != 0 && strict)
            rt_die("disc: seek failed %s", it->path.c_str());
        size_t got = std::fread(out + (a - off), 1, (size_t)(b - a), f);
        if (strict && got != b - a)
            rt_die("disc: short read %s (got %llu, expected %llu)", it->path.c_str(),
                   (unsigned long long)got, (unsigned long long)(b - a));'''

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('output', type=Path)
    a = p.parse_args()
    raw = a.source.read_bytes().replace(b'\r\n', b'\n')
    if hashlib.sha256(raw).hexdigest() != SOURCE_SHA:
        p.error('unexpected WiiKit disc.cpp revision')
    s = raw.decode('utf-8')
    if s.count(OLD) != 1 or a.output.exists():
        p.error('unexpected source or existing output')
    a.output.write_bytes((s.replace(OLD, NEW)).encode('utf-8'))

if __name__ == '__main__':
    main()

#!/usr/bin/env python3
"""Optional bounded host-only wait for an original asset in strict disc mode."""
import argparse
import hashlib
from pathlib import Path

SHA = 'e4d92ef62b2b2b76ad78474417a2c3943972a0c0196e4d098435d055aef4ed3a'
OLD = '''        if (!f) {
            if (strict) rt_die("disc: missing file %s", it->path.c_str());
            continue;
        }'''
NEW = '''        if (!f) {
            // Research only. The stager publishes complete original files atomically.
            const char* wait_env = std::getenv("NITRO_DISC_WAIT_SECONDS");
            char* end = nullptr;
            const long seconds = wait_env ? std::strtol(wait_env, &end, 10) : 0;
            if (strict && wait_env && end != wait_env && *end == '\\0' && seconds > 0 && seconds <= 120) {
                rt_log("nitro disc wait: %s (%llu bytes)", it->path.c_str(), (unsigned long long)it->size);
                auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(seconds);
                while (!f && std::chrono::steady_clock::now() < deadline) {
                    std::this_thread::sleep_for(std::chrono::milliseconds(100));
                    FILE* candidate = std::fopen(it->path.c_str(), "rb");
                    if (candidate) {
                        if (_fseeki64(candidate, 0, SEEK_END) == 0 &&
                            _ftelli64(candidate) >= 0 && (uint64_t)_ftelli64(candidate) == it->size) {
                            f = candidate;
                            rt_log("nitro disc resumed: %s", it->path.c_str());
                        } else std::fclose(candidate);
                    }
                }
            }
            if (!f) {
                if (strict) rt_die("disc: missing file %s", it->path.c_str());
                continue;
            }
        }'''


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('output', type=Path)
    a = p.parse_args()
    raw = a.source.read_bytes().replace(b'\r\n', b'\n')
    if hashlib.sha256(raw).hexdigest() != SHA or a.output.exists():
        p.error('unexpected strict_disc.py source or existing output')
    s = raw.decode('utf-8')
    if s.count(OLD) != 1 or s.count('#include <algorithm>') != 1:
        p.error('unexpected anchors')
    a.output.write_bytes((s.replace('#include <algorithm>', '#include <algorithm>\n#include <chrono>\n#include <thread>\n#include <cstdlib>').replace(OLD, NEW)).encode('utf-8'))


if __name__ == '__main__':
    main()

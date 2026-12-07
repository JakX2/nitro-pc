#!/usr/bin/env python3
"""Instrument the pinned WiiKit renderer without changing queue behavior."""
import argparse
import hashlib
from pathlib import Path

SOURCE_SHA = "ccd0efea9b1cd75cfba5bb506ecc664ffa0d7e8ec0467ec2002de10477aaa905"
CHANGES = {
    "int q_frames = 0;": """int q_frames = 0;
uint64_t q_attempts = 0, q_deferred = 0, q_admitted = 0, q_peak_frames = 0, q_peak_chunks = 0, q_peak_batch = 0;
const bool q_diag = std::getenv("NITRO_QUEUE_DIAG") != nullptr;""",
    "    if (!ok) return false;\n    q.push_back(Chunk{std::move(rec), frames});": """    if (q_diag) { ++q_attempts; if (!ok) ++q_deferred; }
    if (!ok) return false;
    q.push_back(Chunk{std::move(rec), frames});""",
    "    q_frames += frames;": """    q_frames += frames;
    if (q_diag) { ++q_admitted; q_peak_frames = std::max(q_peak_frames, (uint64_t)q_frames); q_peak_chunks = std::max(q_peak_chunks, (uint64_t)q.size()); q_peak_batch = std::max(q_peak_batch, (uint64_t)frames); }""",
    '        if (quit) {\n            rt_log("video:': """        if (quit) {
            if (q_diag) { std::lock_guard<std::mutex> lk(qmx); rt_log("nitro queue: attempts=%llu deferred=%llu admitted=%llu peak_frames=%llu peak_chunks=%llu peak_batch=%llu remaining_frames=%d remaining_chunks=%zu", (unsigned long long)q_attempts, (unsigned long long)q_deferred, (unsigned long long)q_admitted, (unsigned long long)q_peak_frames, (unsigned long long)q_peak_chunks, (unsigned long long)q_peak_batch, q_frames, q.size()); }
            rt_log("video:""",
}

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("output", type=Path)
    a = p.parse_args()
    raw = a.source.read_bytes().replace(b'\r\n', b'\n')
    if hashlib.sha256(raw).hexdigest() != SOURCE_SHA:
        p.error("unexpected WiiKit video.cpp revision")
    if a.output.exists():
        p.error("output already exists")
    source = raw.decode("utf-8")
    for old, new in CHANGES.items():
        if source.count(old) != 1:
            p.error("non-unique source anchor")
        source = source.replace(old, new)
    a.output.write_bytes((source).encode('utf-8'))

if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Experimental frame-sliced renderer execution; apply after queue_diagnostics.py."""
import argparse
import hashlib
from pathlib import Path

SOURCE_SHA = "483e312fdc44dfaa0580b9ab329caa01bd0b93115e616dca3638e9ca0857a628"
CHANGES = {
    "struct Chunk { std::vector<uint8_t> data; int frames; bool readback = false; uint32_t copy = 0; };":
        "struct Chunk { std::vector<uint8_t> data; int frames; bool readback = false; uint32_t copy = 0; size_t offset = 0; };",
    """void exec(const std::vector<uint8_t>& data) {
    const uint8_t* p = data.data();
    const uint8_t* end = p + data.size();""": """int exec(Chunk& c, int max_frames) {
    const uint8_t* p = c.data.data() + c.offset;
    const uint8_t* end = c.data.data() + c.data.size();
    int frames = 0;""",
    "        case VC_FRAME: break;": """        case VC_FRAME:
            ++frames;
            if (max_frames > 0 && frames >= max_frames) { c.offset = (size_t)(p - c.data.data()); return frames; }
            break;""",
    "    }\n}\n\n// ---- presenting -----------------------------------------------------------------------------------":
        "    }\n    c.offset = c.data.size();\n    return frames;\n}\n\n// ---- presenting -----------------------------------------------------------------------------------",
    "            exec(c.data);": """            static const bool slice = std::getenv("NITRO_QUEUE_SLICE") != nullptr;
            int rendered = exec(c, slice ? 1 : 0);""",
    """                q_frames -= c.frames;
                c.data.clear();
                if (spare.size() < 16) spare.push_back(std::move(c.data));""": """                if (rendered > c.frames) rt_die("video: frame count mismatch");
                q_frames -= rendered;
                c.frames -= rendered;
                if (c.offset < c.data.size()) q.push_front(std::move(c));
                else {
                    if (c.frames) rt_die("video: incomplete frame count");
                    c.data.clear();
                    if (spare.size() < 16) spare.push_back(std::move(c.data));
                }""",
}

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("output", type=Path)
    a = p.parse_args()
    raw = a.source.read_bytes()
    if hashlib.sha256(raw).hexdigest() != SOURCE_SHA:
        p.error("unexpected diagnostic video.cpp revision")
    if a.output.exists():
        p.error("output already exists")
    source = raw.decode("utf-8")
    for old, new in CHANGES.items():
        if source.count(old) != 1:
            p.error("non-unique source anchor")
        source = source.replace(old, new)
    a.output.write_text(source, encoding="utf-8", newline="\n")

if __name__ == "__main__":
    main()

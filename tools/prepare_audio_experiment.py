#!/usr/bin/env python3
"""Prepare two independent opt-in audio experiments in an existing private build."""
import argparse
import hashlib
from pathlib import Path

DIGESTS = {
    'hooks.cpp': '9a78ea59a304266a25ef1a003e1463cde14cbb28ec5c88dde3e6a95f29773bd7',
    'recomp_141.cpp': 'fc3e18e72d93a479714d3d7af823a034daf6d92655c2afab39e52ccb5a19e221',
    'audio.cpp': 'bcc01ae78ce04a86a6fbe802a6257515ba93116215eb86f2ea2f02b53a24c70d',
}


def checked(path):
    # Normalize CRLF from a Windows-generated translation, not source content.
    raw = path.read_bytes().replace(b'\r\n', b'\n')
    if hashlib.sha256(raw).hexdigest() != DIGESTS[path.name]:
        raise ValueError(f'unexpected source revision: {path}')
    return raw.decode('utf-8')


def replace_once(source, old, new):
    if source.count(old) != 1:
        raise ValueError(f'non-unique anchor: {old}')
    return source.replace(old, new)


def prepare(hooks, unit, audio):
    hooks = replace_once(hooks, '#include "funcs.h"', '#include "funcs.h"\n#include <cstdlib>\n#include <cstring>')
    hooks = replace_once(hooks, 'extern const PPCHook g_ppc_hooks[] = {', '''// Optional Nitro AI reentry guard: retain the original dispatch by default.
void orig_80496270(PPCContext& c);
static PPCFunc hook_80496270;
void f_80496270(PPCContext& c) {
    static const bool enabled = [] { const char* v = std::getenv("NITRO_AID_GUARD"); return v && !std::strcmp(v, "1"); }();
    if (enabled && hook_80496270) hook_80496270(c); else orig_80496270(c);
}

extern const PPCHook g_ppc_hooks[] = {
    {"__AIDHandler", 0x80496270u, orig_80496270, &hook_80496270},''')
    unit = replace_once(unit, 'void f_80496270(PPCContext& c) {', 'void orig_80496270(PPCContext& c) {')
    audio = replace_once(audio, 'constexpr double kTarget = 0.02, kMaxQueue = 0.1;', 'double kTarget = 0.02;\nconstexpr double kMaxQueue = 0.1;')
    audio = replace_once(audio, '    if (!enabled) return;\n    SDL_SetHint', '''    if (!enabled) return;
    if (const char* v = std::getenv("NITRO_AUDIO_BUFFER_MS")) {
        char* end = nullptr;
        long ms = std::strtol(v, &end, 10);
        if (end != v && *end == '\\0' && ms >= 20 && ms <= 80) kTarget = ms / 1000.0;
        else rt_log("nitro audio: invalid buffer target; using 20 ms");
    }
    const char* guard = std::getenv("NITRO_AID_GUARD");
    rt_log("nitro audio: target %.0f ms; AID guard %s", kTarget * 1000, guard && guard[0] == '1' && guard[1] == '\\0' ? "on" : "off");
    SDL_SetHint''')
    return hooks, unit, audio


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--generated', required=True, type=Path)
    p.add_argument('--patches', required=True, type=Path)
    p.add_argument('--wiikit', required=True, type=Path)
    a = p.parse_args()
    backup = a.generated / '.nitro-audio-originals'
    sources = [a.generated/'hooks.cpp', a.generated/'recomp_141.cpp', a.wiikit/'runtime/audio.cpp']
    out = [*sources[:2], a.patches/'audio.cpp']
    if backup.exists() or out[2].exists() or not a.patches.is_dir():
        p.error('expected an unmodified private build with an existing patches directory')
    try:
        patched = prepare(*(checked(path) for path in sources))
        backup.mkdir()
        for path in sources[:2]:
            (backup/path.name).write_bytes(path.read_bytes())
        for path, content in zip(out, patched):
            path.write_text(content, encoding='utf-8', newline='\n')
    except (OSError, ValueError) as e:
        p.exit(1, f'{e}\n')
    print(f'Audio experiment prepared; generated originals saved in {backup}')
    print('Reconfigure/rebuild with the updated nitro_extra.cmake. Defaults remain 20 ms and guard off.')


if __name__ == '__main__':
    main()

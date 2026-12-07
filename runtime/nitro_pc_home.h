#pragma once
#include "video.h"

namespace nitro_pc_home {
// Match the pinned WiiKit WPAD/Classic button masks. Filter only after
// keyboard, scripted and SDL sources have been merged, before publication.
inline void filter(PadState& remote, ClassicState (&classic)[4], bool allow) {
    if (allow) return;
    remote.buttons &= ~0x8000u;
    for (auto& pad : classic) pad.buttons &= ~0x0800u;
}
}

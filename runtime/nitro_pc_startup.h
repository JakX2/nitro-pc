#pragma once
#include <cstdlib>
#include <cstring>

namespace nitro_pc_startup {
inline bool enabled() {
    static const char* setting = std::getenv("NITRO_SKIP_WII_STARTUP");
    static const bool skip = !setting || std::strcmp(setting,"0") != 0;
    return skip;
}
// Do not bypass state 0, which registers the original sampling callback,
// or state 4, which waits for the game's own completion gate.
inline unsigned state(unsigned original, bool skip) {
    return skip && (original == 1 || original == 2) ? 3u : original;
}
inline unsigned warning_alpha(unsigned original, bool skip) {
    return skip ? 0u : original;
}
inline double frontend_timeout(double original, bool skip, bool logo_ready) {
    return skip && logo_ready ? 1.0 : original;
}
}

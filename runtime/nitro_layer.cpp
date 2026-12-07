#include "rt.h"
#include "video.h"
#include <cstdlib>
#include <cstring>
void nitro_wpad_set_mixed(bool on);
namespace {
PPCFunc original_gesture = nullptr;
uint32_t gesture_direction = 4; // Retail classifier's RC_GESTURE_DOWN result.
// This is an input-level override, not a nitrous/charge/physics modification.
void keyboard_gesture(PPCContext& c) {
    const uint32_t object = c.r[3], sample = c.r[4];
    const bool player_one = c.lr == 0x8021FAF0u && sample == 0x80697638u && ld8(sample + 0x5C) == 1;
    original_gesture(c);
    if (!player_one) return;
    const bool pressed = video_pad().shake;
    const uint32_t original = ld32(object + 0xDE0);
    st32(object + 0xDE0, pressed ? gesture_direction : 0u);
    static bool previous = false;
    if (pressed != previous) {
        rt_log("nitro input: boost %s (gesture %u, original %u)", pressed ? "pressed" : "released", pressed ? gesture_direction : 0, original);
        previous = pressed;
    }
}
void install() {
    wpad_set_kpad_status_size(0xb0);
    const char* pad = std::getenv("NITRO_PC_GAMEPAD");
    const char* mixed_flag = std::getenv("NITRO_PC_MIXED");
    const bool mixed = mixed_flag && !std::strcmp(mixed_flag,"1") && pad && !std::strcmp(pad,"1");
    if (!mixed && pad && std::strcmp(pad, "1") == 0) {
        wpad_set_classic(true);
        rt_log("nitro input: PC gamepad Classic bridge enabled");
        return;
    }
    const char* classic = std::getenv("NITRO_WII_CLASSIC");
    if (classic && std::strcmp(classic, "1") == 0) {
        wpad_set_classic(true);
        rt_log("nitro input: original Wii Classic Controller bridge enabled");
        return;
    }
    const char* profile = std::getenv("NITRO_PC_NUNCHUK");
    if (profile && std::strcmp(profile, "1") == 0) {
        wpad_set_nunchuk(true);
        if (mixed) {
            nitro_wpad_set_mixed(true);
            rt_log("nitro input: experimental mixed keyboard P1 / Classic P2-P4 enabled");
        }
        rt_log("nitro input: keyboard Nunchuk bridge enabled");
        const char* direct = std::getenv("NITRO_PC_NITRO_DIRECT");
        if (!direct || std::strcmp(direct, "0") != 0) {
            const char* direction = std::getenv("NITRO_PC_NITRO_GESTURE");
            if (direction && std::strcmp(direction, "up") == 0) gesture_direction = 3;
            original_gesture = ppc_hook("NitroGestureClassifier", keyboard_gesture);
            if (!original_gesture) rt_die("nitro input: gesture classifier hook missing");
            rt_log("nitro input: direct keyboard boost enabled (gesture %u)", gesture_direction);
        }
    }
}
RtGameLayer layer("nitro-kpad-abi", install);
}

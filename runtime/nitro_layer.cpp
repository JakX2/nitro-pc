#include "rt.h"
#include <cstdlib>
#include <cstring>
namespace {
// Retail KPADRead body and game callers use a 0xB0-byte sample stride.
void install() {
    wpad_set_kpad_status_size(0xb0);
    const char* profile = std::getenv("NITRO_PC_NUNCHUK");
    if (profile && std::strcmp(profile, "1") == 0) {
        wpad_set_nunchuk(true);
        rt_log("nitro input: keyboard Nunchuk bridge enabled");
    }
}
RtGameLayer layer("nitro-kpad-abi", install);
}

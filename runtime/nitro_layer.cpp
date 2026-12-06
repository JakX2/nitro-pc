#include "rt.h"
namespace {
// Retail KPADRead body and game callers use a 0xB0-byte sample stride.
void install() { wpad_set_kpad_status_size(0xb0); }
RtGameLayer layer("nitro-kpad-abi", install);
}

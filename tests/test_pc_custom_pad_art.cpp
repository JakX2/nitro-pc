#include "nitro_pc_art.h"
#include <cassert>
#include <cstdio>

int main() {
    using namespace nitro_pc_art;
    using namespace nitro_pad_bindings;
    assert(custom_pad());
    assert(active().right_stick);
    auto digest=[](const Canvas& c) {
        std::vector<uint8_t> b(4096,0xa5);
        assert(encode(b,16,1024,c));
        return hash(b);
    };
    assert(digest(pad_action(Pickup,false))==digest(glyph('B',false)));
    assert(digest(pad_action(Nitro,false))==digest(glyph('A',false)));
    assert(digest(pad_action(Pickup,true))==digest(glyph('o',false)));
    assert(digest(pad_action(Nitro,true))==digest(glyph('x',false)));
    assert(digest(pad_action(Gas,false))==digest(key_label("LT")));
    assert(digest(pad_action(Brake,false))==digest(key_label("RT")));
    assert(digest(pad_action(Gas,true))==digest(key_label("L2")));
    assert(digest(pad_action(Brake,true))==digest(key_label("R2")));
    std::puts("Custom gamepad artwork follows remapped physical buttons and triggers");
}

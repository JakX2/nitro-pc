#include "nitro_pc_text.h"
#include "nitro_pc_global.h"
#include <cassert>
#include <cstdio>

int main() {
    using namespace nitro_pad_bindings;
    using namespace nitro_pc_text;
    const auto write32=[](std::vector<uint8_t>& b,size_t at,uint32_t v){
        for(unsigned i=0;i<4;++i)b[at+i]=uint8_t(v>>(8*i));
    };
    constexpr size_t at=0x2bf4+0x100;
    std::vector<uint8_t> original(57560,0xa5);
    write32(original,0x24,title_key);write32(original,0x28,0x100);
    const char* old="Press the A Button to continue";
    std::memcpy(original.data()+at,old,std::strlen(old)+1);
    Map remapped;
    assert(parse("2123457667|R",remapped));
    for(const char* mode:{"arrows","wasd","custom","xbox","ps4"}) {
        const bool ps=std::string(mode)=="ps4",pad=ps||std::string(mode)=="xbox";
        for(bool custom:{false,true}) {
            auto bytes=original;
            const auto map=custom?remapped:Map{};
            const std::string expected=pad?(ps?(custom?"Press Circle to continue":"Press X to continue"):(custom?"Press B to continue":"Press A to continue")):"Press Enter to continue";
            assert(patch_title(bytes,mode,map));
            assert(std::string(reinterpret_cast<const char*>(bytes.data()+at))==expected);
            for(size_t i=0;i<bytes.size();++i)
                if(i<at||i>=at+std::strlen(old))assert(bytes[i]==original[i]);
        }
    }
    auto rejected=original;
    assert(!patch_title(rejected,"off")&&rejected==original);
    rejected[at+4]=0;const auto short_slot=rejected;
    assert(!patch_title(rejected,"ps4")&&rejected==short_slot);
    // The full overlay rejects synthetic data rather than bypassing the
    // retail fingerprint. No original assets are required in CI.
    assert(!prepare("synthetic",original,"ps4")&&bytes.empty()&&source_path.empty());

    using namespace nitro_pc_art;
    std::vector<uint8_t> archive(nitro_pc_global::archive_size,0xa5);
    const auto pristine=archive;
    std::vector<uint64_t> hashes;
    Map swapped;
    assert(parse("2123547667|R",swapped)); // Start=Minus
    for(const auto& icon:{key_label("R"),key_label("SHR"),key_label("VIEW"),
                          pad_action(Minus,true,swapped),key_label("F")}) {
        archive=pristine;
        assert(nitro_pc_global::patch_restart(archive.data(),archive.size(),icon));
        for(size_t i=0;i<archive.size();++i)
            if(!(i>=0x25dc00&&i<0x25dc20)&&!(i>=0x27b400&&i<0x27b600))assert(archive[i]==0xa5);
        auto h=hash(archive);
        assert(std::find(hashes.begin(),hashes.end(),h)==hashes.end());
        hashes.push_back(h);
    }
    // Real keyboard-only Remote R2 slot in addition to Classic Minus.
    archive=pristine;
    assert(nitro_pc_global::patch_keyboard_restart(archive.data(),archive.size(),key_label("R")));
    auto expected=pristine;
    assert(nitro_pc_global::encode(expected.data(),expected.size(),0x25a600,0x260a00,key_label("R"),4));
    assert(nitro_pc_global::patch_restart(expected.data(),expected.size(),key_label("R")));
    assert(archive==expected);
    // Verified constant-pointer layout: redirect CROSS to existing CLASSIC_R.
    std::vector<uint8_t> constants(3874,0xa5);
    const uint8_t ptr[]={0,0,0x0a,0xcc};
    std::memcpy(constants.data()+0x30c,ptr,4);
    std::memcpy(constants.data()+0xacc,"CROSS",6);
    std::memcpy(constants.data()+0xa40,"CLASSIC_R",10);
    auto modified=constants;
    assert(nitro_pc_global::redirect_controls_gas(modified));
    assert(modified[0x30f]==0x40);
    for(size_t i=0;i<constants.size();++i)if(i!=0x30f)assert(constants[i]==modified[i]);
    assert(!nitro_pc_global::redirect_controls_gas(modified));
    assert(!nitro_pc_global::prepare_controls("synthetic",constants));
    assert(!nitro_pc_global::keyboard_menu_separated());
    for(const auto& gas:{key_label("^"),key_label("W"),key_label("F")}) {
        for(bool separate:{false,true}) {
            archive=pristine;expected=pristine;
            assert(nitro_pc_global::patch_keyboard_accept(archive.data(),archive.size(),gas,separate));
            assert(nitro_pc_global::encode(expected.data(),expected.size(),0x25c000,0x263100,separate?glyph('e',true):gas,4));
            if(separate)assert(nitro_pc_global::encode(expected.data(),expected.size(),0x25f000,0x27fc00,gas,4));
            assert(archive==expected);
        }
    }
    std::puts("Title, both restart slots, separate keyboard accept/gas and constant guards passed");
}

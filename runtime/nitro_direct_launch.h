#pragma once
#include <filesystem>
#include <string>

namespace nitro_direct {
inline std::filesystem::path game_root(const std::filesystem::path& exe) {
    const auto dir=exe.parent_path();
    // Existing owner layout: <root>/build-release/build/nitro.exe.
    if(dir.filename()=="build" && dir.parent_path().filename()=="build-release")
        return dir.parent_path().parent_path();
    return dir;
}
// Windows CommandLineToArgvW-compatible quoting, including trailing slashes.
inline std::wstring quote(const std::wstring& value) {
    std::wstring out=L"\"";
    size_t slash=0;
    for(wchar_t c:value) {
        if(c==L'\\') {++slash;continue;}
        if(c==L'"')out.append(slash*2+1,L'\\');
        else out.append(slash,L'\\');
        slash=0;out+=c;
    }
    out.append(slash*2,L'\\');out+=L'"';
    return out;
}
#ifdef _WIN32
int launch();
#endif
}

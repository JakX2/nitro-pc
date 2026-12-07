#include "nitro_direct_launch.h"
#include <cassert>
#include <filesystem>

int main(int argc,char** argv) {
#ifdef _WIN32
    if(argc==2 && std::string(argv[1])=="--invoke") return nitro_direct::launch();
#else
    (void)argc;(void)argv;
#endif
    using namespace nitro_direct;
    namespace fs=std::filesystem;
    const auto root=fs::path("Nitro folder");
    assert(game_root(root/"build-release"/"build"/"nitro.exe")==root);
    assert(game_root(root/"nitro.exe")==root);
    assert(game_root(root/"other"/"nitro.exe")==root/"other");
    assert(quote(L"")==L"\"\"");
    assert(quote(L"hello world")==L"\"hello world\"");
    assert(quote(L"folder\\")==L"\"folder\\\\\"");
    assert(quote(L"a\"b")==L"\"a\\\"b\"");
}

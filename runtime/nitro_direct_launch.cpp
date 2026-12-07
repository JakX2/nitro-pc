// No-argument Windows startup uses exactly the same settings, validation,
// profile resolution and logging as the graphical launcher.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include "nitro_direct_launch.h"
#include <vector>

namespace nitro_direct {
static int fail(const std::wstring& message) {
    MessageBoxW(nullptr,message.c_str(),L"Nitro startup error",MB_OK|MB_ICONERROR);
    return 2;
}
int launch() {
    try {
        std::vector<wchar_t> module(32768),system(32768);
        const DWORD n=GetModuleFileNameW(nullptr,module.data(),DWORD(module.size()));
        if(!n||n>=module.size())return fail(L"Cannot resolve the Nitro executable path.");
        const UINT m=GetSystemDirectoryW(system.data(),UINT(system.size()));
        if(!m||m>=system.size())return fail(L"Cannot locate Windows PowerShell.");
        const std::filesystem::path exe(std::wstring(module.data(),n));
        const auto dir=exe.parent_path(),root=game_root(exe);
        const auto script=dir/L"launcher"/L"nitro_launcher.ps1";
        if(!std::filesystem::is_regular_file(script))
            return fail(L"Missing launcher files beside nitro.exe. Rebuild or repair the installation.");
        const auto powershell=std::filesystem::path(std::wstring(system.data(),m))/L"WindowsPowerShell"/L"v1.0"/L"powershell.exe";
        std::wstring command=quote(powershell.wstring())+
            L" -NoProfile -STA -ExecutionPolicy Bypass -File "+quote(script.wstring())+
            L" -Root "+quote(root.wstring())+L" -PlayNow";
        STARTUPINFOW startup{};startup.cb=sizeof(startup);
        PROCESS_INFORMATION process{};
        if(!CreateProcessW(powershell.c_str(),command.data(),nullptr,nullptr,FALSE,
                           CREATE_NO_WINDOW,nullptr,root.c_str(),&startup,&process))
            return fail(L"Could not start the Nitro settings helper (Windows error "+
                        std::to_wstring(GetLastError())+L").");
        CloseHandle(process.hThread);
        const DWORD wait=WaitForSingleObject(process.hProcess,INFINITE);
        DWORD code=2;
        const bool ok=wait==WAIT_OBJECT_0&&GetExitCodeProcess(process.hProcess,&code);
        CloseHandle(process.hProcess);
        if(!ok)return fail(L"Could not obtain the Nitro process exit status.");
        // The helper reports runtime errors and keeps logs in the game root.
        return int(code);
    } catch(const std::exception&) {
        return fail(L"Could not initialize direct launch. Check the installation paths.");
    }
}
}

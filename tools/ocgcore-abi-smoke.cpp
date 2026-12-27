// Loads ocgcore.dll and proves its C ABI answers at runtime.
// Build: cl /nologo /EHsc /std:c++17 /Fe:abi_smoke.exe /Fo:abi_smoke.obj ocgcore-abi-smoke.cpp
// Run:   abi_smoke.exe path\to\ocgcore.dll
#include <windows.h>
#include <cstdio>

typedef void (*GetVersionFn)(int*, int*);

int main(int argc, char** argv) {
    if (argc < 2) {
        std::printf("usage: abi_smoke <path to ocgcore.dll>\n");
        return 64;
    }
    HMODULE mod = LoadLibraryA(argv[1]);
    if (!mod) {
        std::printf("ABI: LoadLibrary failed, GetLastError=%lu\n", GetLastError());
        return 1;
    }
    auto getVersion = reinterpret_cast<GetVersionFn>(GetProcAddress(mod, "OCG_GetVersion"));
    if (!getVersion) {
        std::printf("ABI: OCG_GetVersion not exported\n");
        return 2;
    }
    int major = -1, minor = -1;
    getVersion(&major, &minor);
    std::printf("ABI: OCG_GetVersion -> %d.%d\n", major, minor);

    const char* required[] = {
        "OCG_CreateDuel", "OCG_DestroyDuel", "OCG_DuelNewCard", "OCG_StartDuel",
        "OCG_DuelProcess", "OCG_DuelGetMessage", "OCG_DuelSetResponse", "OCG_LoadScript",
    };
    int missing = 0;
    for (const char* name : required) {
        if (!GetProcAddress(mod, name)) {
            std::printf("ABI: missing entry point %s\n", name);
            ++missing;
        }
    }
    std::printf("ABI: %s (%d missing of 8)\n", missing == 0 ? "all required entry points present" : "INCOMPLETE", missing);
    FreeLibrary(mod);
    if (missing != 0) return 3;
    if (major != 11) {
        std::printf("ABI: unexpected major version %d, expected 11\n", major);
        return 4;
    }
    std::printf("ABI: PASS\n");
    return 0;
}

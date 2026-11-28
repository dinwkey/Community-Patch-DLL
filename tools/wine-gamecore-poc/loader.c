/* Standalone Win32 ABI smoke probe. No GameCore source or game assets required
 * to build it. See CvDllInterfaces.h for the frozen ICvGameContext1 interface. */
#include <windows.h>
#include <stdio.h>
#include <string.h>

typedef void *(__cdecl *get_context_fn)(void);
typedef const char *(__stdcall *get_version_fn)(void *);

int main(int argc, char **argv)
{
    SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX | SEM_NOOPENFILEERRORBOX);
    setvbuf(stdout, NULL, _IONBF, 0);
    if (sizeof(void *) != 4) return 2;
    if (argc == 2 && strcmp(argv[1], "--control") == 0) {
        HMODULE control = LoadLibraryA("kernel32.dll");
        if (!control || !GetProcAddress(control, "GetTickCount") || !FreeLibrary(control))
            return 3;
        puts("WINE_X86_CONTROL_PASS");
        return 0;
    }
    if (argc != 1) return 4;

    puts("STAGE LoadLibrary");
    HMODULE module = LoadLibraryA(".\\CvGameCore_Expansion2.dll");
    if (!module) {
        printf("LOAD_FAILED win32_error=%lu\n", (unsigned long)GetLastError());
        return 10;
    }
    puts("GAMECORE_LOAD_PASS");
    FARPROC proc = GetProcAddress(module, "DllGetGameContext");
    if (!proc) {
        printf("EXPORT_FAILED win32_error=%lu\n", (unsigned long)GetLastError());
        return 11;
    }
    get_context_fn get_context;
    _Static_assert(sizeof(get_context) == sizeof(proc), "Win32 function pointer size");
    memcpy(&get_context, &proc, sizeof(get_context));
    puts("STAGE DllGetGameContext");
    void *context = get_context();
    if (!context || context != get_context()) {
        puts("CONTEXT_FAILED");
        return 12;
    }
    puts("GAMECORE_CONTEXT_PASS");

    /* MSVC x86, ICvUnknown has two virtual slots (QueryInterface, Destroy);
       ICvGameContext1 adds GetDLLGUID then GetDLLVersion. DLLCALL is __stdcall.
       Only read this immutable version string; do not initialize gameplay. */
    void **vtable = NULL;
    memcpy(&vtable, context, sizeof(vtable));
    if (!vtable || !vtable[3]) return 13;
    get_version_fn get_version;
    _Static_assert(sizeof(get_version) == sizeof(vtable[3]), "Win32 vtable slot size");
    memcpy(&get_version, &vtable[3], sizeof(get_version));
    puts("STAGE GetDLLVersion");
    const char *version = get_version(context);
    if (!version || !*version) return 13;
    printf("GAMECORE_VERSION_PASS version=%s\n", version);

    puts("STAGE FreeLibrary");
    if (!FreeLibrary(module) || GetModuleHandleA("CvGameCore_Expansion2.dll") != NULL)
        return 14;
    puts("GAMECORE_UNLOAD_PASS");
    return 0;
}

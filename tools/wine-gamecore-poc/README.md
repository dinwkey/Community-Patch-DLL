# GameCore Wine proof of concept

This isolated test checks Wine x86 and a genuine 32-bit MSVC GameCore DLL: PE/import inspection, LoadLibrary, DllGetGameContext (stable singleton), the frozen ICvGameContext1 GetDLLVersion call, then FreeLibrary. No engine facade, database initialization, game turns, or frontend IPC are tested.

The CI workflow builds the pinned custom source commit e6b4c3fd07f01716abe0e2392b7218cf32a6c869 in Release using VC9 SP1. It verifies the fresh artifact SHA256 before running the strict Linux probe. The independent preflight uses the older checked-in DLL solely to diagnose Wine/runtime availability. Missing game imports are BLOCKED, never a GameCore pass; the strict job fails in that case.

The shipped GameCore imports proprietary Civ V database/localization/Lua DLLs, which are not in this source repository. CI does not download or redistribute those files. On Ubuntu 24.04 with a legitimate game installation, run:

```sh
bash tools/wine-gamecore-poc/install-ubuntu.sh
bash tools/wine-gamecore-poc/smoke.sh /path/to/fresh/CvGameCore_Expansion2.dll /path/to/report strict /path/to/owned/CivV
```

Use an absolute installed-game directory containing CvGameDatabaseWin32Final Release.dll, CvLocalizationWin32Final Release.dll and lua51_Win32.dll. A fresh isolated 32-bit Wine prefix is used. Wine's built-in CRT is tried first; if genuine VC9 SP1 runtime is required, provision it separately before further ABI/gameplay tests. No Windows or Linux game installations are modified by this probe.

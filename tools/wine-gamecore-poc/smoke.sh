#!/usr/bin/env bash
set -euo pipefail
# Usage: bash smoke.sh GAMECORE_DLL REPORT_DIR strict|preflight [OWNED_GAME_DLL_DIR]
# preflight may report BLOCKED for known absent game dependencies, but never
# promotes that to a GameCore pass. strict requires actual load and context.
if [[ $# -lt 3 || $# -gt 4 || ( "$3" != strict && "$3" != preflight ) ]]; then
  echo "Usage: $0 GAMECORE_DLL REPORT_DIR strict|preflight [OWNED_GAME_DLL_DIR]" >&2
  exit 2
fi
if [[ -z "${DISPLAY:-}" ]]; then
  exec xvfb-run -a bash "$0" "$@"
fi
script_dir=$(cd "$(dirname "$0")" && pwd)
dll=$(realpath "$1")
mkdir -p "$2"
report=$(realpath "$2")
mode=$3
runtime_dir=${4:-}
if [[ -n "$runtime_dir" ]]; then runtime_dir=$(realpath "$runtime_dir"); fi
stage=$(mktemp -d)
export WINEPREFIX="$stage/prefix"
export WINEARCH=win32
export WINEDLLOVERRIDES="mscoree,mshtml="
cleanup() {
  WINEDEBUG=-all timeout --kill-after=5s 15s wineserver -k || true
  rm -rf "$stage"
}
trap cleanup EXIT
cd "$stage"
cp "$dll" CvGameCore_Expansion2.dll
# Proprietary Civ V runtime DLLs are never downloaded or fabricated by this test.
# A local user may supply the DLLs from their own installed game.
if [[ -n "$runtime_dir" ]]; then
  for name in "CvGameDatabaseWin32Final Release.dll" "CvLocalizationWin32Final Release.dll" "lua51_Win32.dll"; do
    cp "$runtime_dir/$name" .
  done
fi
# Report exactly which binary was tested and its PE architecture/imports.
sha256sum CvGameCore_Expansion2.dll | tee "$report/sha256.txt"
i686-w64-mingw32-objdump -f CvGameCore_Expansion2.dll | tee "$report/pe-architecture.txt"
grep -q 'file format pei-i386' "$report/pe-architecture.txt"
i686-w64-mingw32-objdump -p CvGameCore_Expansion2.dll > "$report/pe-details.txt"
grep -i 'DLL Name:' "$report/pe-details.txt" | tee "$report/imports.txt"
i686-w64-mingw32-gcc -std=c11 -Wall -Wextra -Werror -O2 "$script_dir/loader.c" -o loader.exe
wine --version | tee "$report/wine-version.txt"
WINEDEBUG=-all timeout --kill-after=10s 120s wineboot --init > "$report/wineboot.log" 2>&1
WINEDEBUG=-all timeout --kill-after=10s 60s wine ./loader.exe --control 2>&1 | tee "$report/control.log"
grep -q '^WINE_X86_CONTROL_PASS' "$report/control.log"
set +e
WINEDEBUG=-all,err+module,+loaddll timeout --kill-after=10s 120s wine ./loader.exe 2>&1 | tee "$report/gamecore.log"
rc=${PIPESTATUS[0]}
set -e
if [[ "$rc" == 0 ]] &&
   grep -q '^GAMECORE_LOAD_PASS' "$report/gamecore.log" &&
   grep -q '^GAMECORE_CONTEXT_PASS' "$report/gamecore.log" &&
   grep -q '^GAMECORE_VERSION_PASS' "$report/gamecore.log" &&
   grep -q '^GAMECORE_UNLOAD_PASS' "$report/gamecore.log"; then
  result="PASS: GameCore load, singleton, version and unload (not gameplay)"
elif [[ "$rc" == 10 ]] && grep -Ei 'Library (CvGameDatabaseWin32Final Release\.dll|CvLocalizationWin32Final Release\.dll|lua51_Win32\.dll).*not found' "$report/gamecore.log"; then
  result="BLOCKED: missing genuine Civ V runtime DLL(s); GameCore execution not established"
else
  result="FAIL: GameCore loader/ABI/cleanup probe (exit $rc); inspect Wine log"
fi
echo "$result" | tee "$report/result.txt"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  printf '### Wine x86 GameCore %s\n\n%s\n\nThe control tests the Wine environment only. No gameplay or database initialization is claimed.\n' "$mode" "$result" >> "$GITHUB_STEP_SUMMARY"
fi
if [[ "$result" == PASS:* ]]; then exit 0; fi
if [[ "$mode" == preflight && "$result" == BLOCKED:* ]]; then exit 0; fi
exit 1

#!/usr/bin/env bash
set -euo pipefail
sudo dpkg --add-architecture i386
sudo apt-get update
sudo apt-get install -y --no-install-recommends wine wine32:i386 gcc-mingw-w64-i686 binutils-mingw-w64-i686 xvfb xauth
wine --version
i686-w64-mingw32-gcc --version

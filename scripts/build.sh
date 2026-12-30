#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mode="${1:-device}"
: "${CIQ_SDK:?Set CIQ_SDK to an installed Connect IQ SDK directory}"
: "${CIQ_KEY:?Set CIQ_KEY to an existing private developer key in DER format, outside the repository}"
CIQ_SDK="$(cd "$CIQ_SDK" && pwd)"
CIQ_KEY="$(cd "$(dirname "$CIQ_KEY")" && pwd)/$(basename "$CIQ_KEY")"
test -r "$CIQ_KEY"
cd "$root/Watchface"
mkdir -p bin
case "$mode" in
  smoke)
    rm -f bin/SolarRing-generic.prg
    "$CIQ_SDK/bin/monkeyc" -f monkey.jungle -o bin/SolarRing-generic.prg -y "$CIQ_KEY" -w
    test -s bin/SolarRing-generic.prg
    echo 'Generic compile only: no Forerunner 965 device definition or simulator verified.'
    ;;
  device)
    rm -f bin/SolarRing.prg
    "$CIQ_SDK/bin/monkeyc" -f monkey.jungle -d fr965 -o bin/SolarRing.prg -y "$CIQ_KEY" -w
    test -s bin/SolarRing.prg
    ;;
  export)
    rm -f bin/SolarRing.iq
    # First fail closed if the actual target cannot be built.
    bash "$root/scripts/build.sh" device
    "$CIQ_SDK/bin/monkeyc" -f monkey.jungle -e -r -w -o bin/SolarRing.iq -y "$CIQ_KEY"
    test -s bin/SolarRing.iq
    # Garmin SDK exports .iq as a 7-Zip archive (not necessarily ZIP).
    if command -v 7zz >/dev/null 2>&1; then
      7zz t bin/SolarRing.iq
    elif command -v 7z >/dev/null 2>&1; then
      7z t bin/SolarRing.iq
    elif command -v 7zr >/dev/null 2>&1; then
      7zr t bin/SolarRing.iq
    else
      echo 'Install 7-Zip to validate the exported IQ archive.' >&2
      exit 1
    fi
    ;;
  *) echo 'Usage: build.sh [smoke|device|export]' >&2; exit 2;;
esac

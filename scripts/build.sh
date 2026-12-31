#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mode="${1:-device}"
: "${CIQ_SDK:?Set CIQ_SDK to an installed Connect IQ SDK directory}"
: "${CIQ_KEY:?Set CIQ_KEY to an existing private developer key in DER format, outside the repository}"
CIQ_SDK="$(cd "$CIQ_SDK" && pwd)"
CIQ_KEY="$(cd "$(dirname "$CIQ_KEY")" && pwd)/$(basename "$CIQ_KEY")"
test -r "$CIQ_KEY"
python3 "$root/scripts/validate-assets.py"
python3 "$root/scripts/check-sdk-compatibility.py" "$CIQ_SDK" 5.2.0
cd "$root/Watchface"
mkdir -p bin
case "$mode" in
  smoke)
    rm -f bin/SolarRing-generic.prg
    "$CIQ_SDK/bin/monkeyc" -f monkey.jungle -o bin/SolarRing-generic.prg -y "$CIQ_KEY" -w
    test -s bin/SolarRing-generic.prg
    echo 'Generic compile only: no Forerunner 965 device definition or simulator verified.'
    ;;
  test-smoke)
    rm -f bin/SolarRing-test-generic.prg
    "$CIQ_SDK/bin/monkeyc" -f monkey.jungle -t -o bin/SolarRing-test-generic.prg -y "$CIQ_KEY" -w
    test -s bin/SolarRing-test-generic.prg
    echo 'Generic regression bundle compiled; tests are not executed.'
    ;;
  device)
    rm -f bin/SolarRing.prg
    "$CIQ_SDK/bin/monkeyc" -f monkey.jungle -d fr965 -o bin/SolarRing.prg -y "$CIQ_KEY" -w
    test -s bin/SolarRing.prg
    ;;
  test)
    rm -f bin/SolarRing-test.prg
    "$CIQ_SDK/bin/monkeyc" -f monkey.jungle -d fr965 -t -o bin/SolarRing-test.prg -y "$CIQ_KEY" -w
    test -s bin/SolarRing-test.prg
    echo 'Test bundle compiled; execute on supported simulator separately.'
    ;;
  export)
    rm -f bin/SolarRing.iq
    # First fail closed if the actual target cannot be built.
    bash "$root/scripts/build.sh" device
    "$CIQ_SDK/bin/monkeyc" -f monkey.jungle -e -r -w -o bin/SolarRing.iq -y "$CIQ_KEY"
    test -s bin/SolarRing.iq
    bash "$root/scripts/build.sh" verify
    ;;
  verify)
    test -s bin/SolarRing.iq
    # Verify both the archive and signed manifest, and compare the embedded
    # public key with the release key without exposing the private key.
    seven=""
    for cli in 7zr 7zz 7z; do
      if command -v "$cli" >/dev/null 2>&1; then seven="$cli"; break; fi
    done
    if [[ -z "$seven" ]]; then echo 'Install 7-Zip to validate the exported IQ archive.' >&2; exit 1; fi
    "$seven" t bin/SolarRing.iq
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    "$seven" x -y "-o$tmp" bin/SolarRing.iq >/dev/null
    openssl dgst -sha256 -keyform DER -verify "$tmp/dev_key.pub" -signature "$tmp/manifest.sig2" "$tmp/manifest.xml"
    openssl pkey -inform DER -in "$CIQ_KEY" -pubout -outform DER | cmp - "$tmp/dev_key.pub"
    python3 "$root/scripts/validate-release.py" "$tmp"
    echo 'Archive, signed manifest, package identity and release public key verified.'
    ;;
  *) echo 'Usage: build.sh [smoke|test-smoke|device|test|export|verify]' >&2; exit 2;;
esac

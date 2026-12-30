#!/usr/bin/env bash
set -euo pipefail
# Garmin's own pinned SDK archive; device profiles are supplied separately by SDK Manager.
version=9.3.1
archive=connectiq-sdk-lin-9.3.1-2026-12-07-7ab200325.zip
checksum=3547bb543c276a1bdf9a5c28638ebec83cb473cd92174994c2e08297882488f4
dest="${1:?Usage: install-sdk.sh /path/to/sdk}"
if [[ -x "$dest/bin/monkeyc" ]] && [[ "$(cat "$dest/bin/version.txt")" == "$version" ]]; then exit 0; fi
mkdir -p "$dest"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl --fail --location --silent --show-error --retry 3 "https://developer.garmin.com/downloads/connect-iq/sdks/$archive" -o "$tmp/sdk.zip"
printf '%s  %s\n' "$checksum" "$tmp/sdk.zip" | sha256sum --check -
unzip -q "$tmp/sdk.zip" -d "$dest"
"$dest/bin/monkeyc" -v

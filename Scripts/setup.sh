#!/bin/bash
# One-time setup for 30Remote.
#   ./Scripts/setup.sh              downloads the player framework and creates your signing file
#   ./Scripts/setup.sh TEAMID       same, and fills in your Apple development team ID
set -euo pipefail
cd "$(dirname "$0")/.."

# 1. VideoLAN's tvOS player framework (TVVLCKit 3.7.3), checked against its published SHA-256.
if [[ ! -d Vendor/TV/TVVLCKit.xcframework || ! -f Vendor/TV/COPYING.txt ]]; then
    echo "Downloading TVVLCKit 3.7.3 from VideoLAN (about 120 MB)..."
    mkdir -p Vendor/TV
    file=$(mktemp)
    trap 'rm -f "$file"' EXIT
    curl -fL --retry 3 --proto '=https' --proto-redir '=https' \
      https://download.videolan.org/cocoapods/prod/TVVLCKit-3.7.3-319ed2c0-79128878.tar.xz -o "$file"
    echo "b5f90c226ed54d9dc1c03901c60dc7749b74a53caace2c3047e4c0b7a063e46c  $file" | shasum -a 256 -c -
    tar xf "$file" -C Vendor/TV --strip-components 1 TVVLCKit-binary/TVVLCKit.xcframework TVVLCKit-binary/COPYING.txt
    echo "TVVLCKit ready."
else
    echo "TVVLCKit already present."
fi

# 2. Personal signing settings (never committed).
local_file=Config/Local.xcconfig
if [[ ! -f $local_file ]]; then
    user=$(whoami | tr -cd '[:alnum:]' | tr '[:upper:]' '[:lower:]')
    suffix=$(LC_ALL=C tr -dc 'a-z0-9' </dev/urandom | head -c 5 || true)
    {
        echo "// Your personal signing settings. This file is ignored by git."
        echo "BUNDLE_ID_PREFIX = com.${user:-me}.${suffix}"
        echo "DEVELOPMENT_TEAM = ${1:-}"
    } > "$local_file"
    echo "Created $local_file with a unique bundle ID."
elif [[ -n "${1:-}" ]]; then
    sed -i '' "s/^DEVELOPMENT_TEAM = .*/DEVELOPMENT_TEAM = $1/" "$local_file"
    echo "Updated team ID in $local_file."
fi
cat "$local_file"
echo
echo "Done. Open 30Remote.xcodeproj in Xcode."

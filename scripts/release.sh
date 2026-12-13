#!/bin/zsh
# Builds Harbor and packages it for a GitHub release.
#   ./scripts/release.sh   ->  dist/Harbor.dmg and dist/Harbor.zip
set -euo pipefail
cd "$(dirname "$0")/.."

./build.sh
rm -rf dist && mkdir -p dist

# Zip (ditto keeps the app bundle's metadata intact).
ditto -c -k --keepParent build/Harbor.app dist/Harbor.zip

# Disk image with an Applications shortcut to drag onto.
STAGE=$(mktemp -d)
cp -R build/Harbor.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname Harbor -srcfolder "$STAGE" -ov -format UDZO dist/Harbor.dmg >/dev/null
rm -rf "$STAGE"

ls -lh dist

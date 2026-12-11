#!/bin/zsh
# Builds build/Harbor.app (universal: Apple silicon + Intel).
#   ./build.sh            build only
#   ./build.sh --install  build, copy to ~/Applications and launch
set -euo pipefail
cd "$(dirname "$0")"

APP=build/Harbor.app
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

[[ -f Resources/AppIcon.icns ]] || ./scripts/make-icon.sh

for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos13.0" Sources/*.swift -o "build/Harbor-$arch"
done
lipo -create build/Harbor-arm64 build/Harbor-x86_64 -output "$APP/Contents/MacOS/Harbor"
rm build/Harbor-arm64 build/Harbor-x86_64

cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP" >/dev/null 2>&1
echo "Built $APP"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x Harbor 2>/dev/null && sleep 1 || true
  mkdir -p ~/Applications
  rm -rf ~/Applications/Harbor.app
  cp -R "$APP" ~/Applications/
  open ~/Applications/Harbor.app
  echo "Installed to ~/Applications/Harbor.app and launched"
fi

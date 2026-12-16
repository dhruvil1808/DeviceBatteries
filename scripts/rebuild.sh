#!/bin/zsh
# Rebuild, re-sign and relaunch Batteries Hub (run every 7 days with a free Apple developer account).
set -euo pipefail
cd "${0:A:h}/.."
xcodegen generate --quiet
xcodebuild -project DeviceBatteries.xcodeproj -scheme BatteriesHub -configuration Release \
  -destination 'platform=macOS' -derivedDataPath build -allowProvisioningUpdates build \
  > build/last-build.log 2>&1 || { tail -20 build/last-build.log; exit 1; }
pkill -x BatteriesHub 2>/dev/null || true
mkdir -p ~/Applications
rm -rf ~/Applications/BatteriesHub.app
cp -R build/Build/Products/Release/BatteriesHub.app ~/Applications/
# Keep only the installed copy registered, so Spotlight/widget gallery show the right app and icon.
LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$LSREG" -u build/Build/Products/Release/BatteriesHub.app 2>/dev/null || true
"$LSREG" -f ~/Applications/BatteriesHub.app
open ~/Applications/BatteriesHub.app
echo "Batteries Hub rebuilt and relaunched from ~/Applications (signed until $(date -v+7d '+%b %d'))."

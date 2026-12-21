#!/bin/zsh
# Rebuild and relaunch Batteries Hub. The Mac app has no provisioning profile, so it stays valid
# as long as the Apple Development certificate does (check below).
set -euo pipefail
cd "${0:A:h}/.."

# Settings: config.env (not committed) can set TEAM_ID and BUNDLE_PREFIX; otherwise they're derived.
[[ -f config.env ]] && source config.env
if [[ -z "${TEAM_ID:-}" ]]; then
  TEAM_ID=$(security find-certificate -c "Apple Development" -p 2>/dev/null \
    | openssl x509 -noout -subject -nameopt multiline 2>/dev/null \
    | awk -F' = ' '/organizationalUnitName/ {print $2; exit}')
fi
if [[ -z "${TEAM_ID:-}" ]]; then
  echo "No Apple Development certificate found. Open Xcode → Settings → Accounts, add your Apple ID,"
  echo "then Manage Certificates → + → Apple Development. Or set TEAM_ID in config.env."
  exit 1
fi
BUNDLE_PREFIX=${BUNDLE_PREFIX:-com.devicebatteries.${(L)TEAM_ID}}
export TEAM_ID BUNDLE_PREFIX
echo "Building with team $TEAM_ID, bundle prefix $BUNDLE_PREFIX"
mkdir -p build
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
# macOS keeps the old widget process (and its old code) running after an update; it restarts on demand.
pkill -x BatteriesWidget 2>/dev/null || true
open ~/Applications/BatteriesHub.app
CERT_END=$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
echo "Batteries Hub rebuilt and relaunched from ~/Applications (signing certificate valid until ${CERT_END:-unknown})."

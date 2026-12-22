#!/bin/zsh
# Rebuild and relaunch MacExtras. The Mac app has no provisioning profile, so it stays valid
# as long as the Apple Development certificate does (check below).
set -euo pipefail
cd "${0:A:h}/.."

# Tools. xcodebuild fails here when only the Command Line Tools are installed or selected.
if ! xcode_error=$(xcodebuild -version 2>&1); then
  echo "Xcode isn't ready: $xcode_error"
  echo "Install Xcode from the App Store and open it once. If it's already installed, run:"
  echo "  sudo xcode-select -s /Applications/Xcode.app && sudo xcodebuild -license accept"
  exit 1
fi
if ! command -v xcodegen >/dev/null; then
  echo "XcodeGen isn't installed. Run: brew install xcodegen"
  echo "(No Homebrew yet? Get it from https://brew.sh)"
  exit 1
fi

# Settings: config.env (not committed) can set TEAM_ID and BUNDLE_PREFIX; otherwise they're derived.
[[ -f config.env ]] && source config.env
if [[ -z "${TEAM_ID:-}" ]]; then
  TEAM_ID=$(security find-certificate -c "Apple Development" -p 2>/dev/null \
    | openssl x509 -noout -subject -nameopt multiline 2>/dev/null \
    | awk -F' = ' '/organizationalUnitName/ {print $2; exit}') || true   # no certificate: explained below
fi
if [[ -z "${TEAM_ID:-}" ]]; then
  echo "No Apple Development certificate found. In Xcode:"
  echo "  1. Settings → Accounts → + → Apple ID, and sign in (a free account works)"
  echo "  2. Select your team → Manage Certificates… → + → Apple Development"
  echo "Then run this script again."
  exit 1
fi
BUNDLE_PREFIX=${BUNDLE_PREFIX:-com.devicebatteries.${(L)TEAM_ID}}
export TEAM_ID BUNDLE_PREFIX
echo "Building with team $TEAM_ID, bundle prefix $BUNDLE_PREFIX"
mkdir -p build
xcodegen generate --quiet
# Put together anew each time: Xcode sometimes keeps an old copy of the helper inside.
rm -rf build/Build/Products/Release/MacExtras.app
xcodebuild -project DeviceBatteries.xcodeproj -scheme MacExtras -configuration Release \
  -destination 'platform=macOS' -derivedDataPath build -allowProvisioningUpdates build \
  > build/last-build.log 2>&1 || { tail -20 build/last-build.log; exit 1; }
if ! cmp -s build/Build/Products/Release/DeviceReader build/Build/Products/Release/MacExtras.app/Contents/MacOS/DeviceReader; then
  echo "The helper inside the app isn't the one just built. Delete the build folder and run this script again."
  exit 1
fi
pkill -x MacExtras 2>/dev/null || true
pkill -x BatteriesHub 2>/dev/null || true   # the app's name before it got sound and shortcuts
mkdir -p ~/Applications
rm -rf ~/Applications/MacExtras.app ~/Applications/BatteriesHub.app
cp -R build/Build/Products/Release/MacExtras.app ~/Applications/
# Keep only the installed copy registered, so Spotlight/widget gallery show the right app and icon.
LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$LSREG" -u build/Build/Products/Release/MacExtras.app 2>/dev/null || true
"$LSREG" -f ~/Applications/MacExtras.app
# macOS keeps the old widget process (and its old code) running after an update; it restarts on demand.
pkill -x BatteriesWidget 2>/dev/null || true
open ~/Applications/MacExtras.app
CERT_END=$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2) || true
echo "MacExtras rebuilt and relaunched from ~/Applications (signing certificate valid until ${CERT_END:-unknown})."

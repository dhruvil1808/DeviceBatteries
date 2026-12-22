#!/bin/zsh
# Packs the app that scripts/rebuild.sh built into build/MacExtras-<version>.dmg, to copy to your other Macs or a friend's.
# With --upload it's also added to the GitHub release v<version> as MacExtras.dmg, the name the README links to.
# It's signed with your Apple Development certificate, not a Developer ID, so on another Mac it opens only after
# System Settings → Privacy & Security → Open Anyway. The app inside carries your team id and app id.
set -euo pipefail
cd "${0:A:h}/.."

APP=build/Build/Products/Release/MacExtras.app
if [[ ! -d $APP ]]; then
  echo "Run scripts/rebuild.sh first."
  exit 1
fi
if ! codesign --verify --deep --strict "$APP" 2>/dev/null; then
  echo "The built app's signature isn't valid. Run scripts/rebuild.sh again."
  exit 1
fi

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
DMG=build/MacExtras-$VERSION.dmg
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT

ditto "$APP" "$STAGE/MacExtras.app"
ln -s /Applications "$STAGE/Applications"
cat > "$STAGE/Read Me.txt" <<EOF
MacExtras $VERSION

1. Drag MacExtras onto Applications.
2. Open it. macOS says it can't check the app, because it isn't from the App Store or a known developer.
   Click Done, then go to System Settings → Privacy & Security, scroll down, click Open Anyway and enter your password.
3. It opens in the notch, or in the menu bar on Macs without one.
4. Optional: right-click the desktop → Edit Widgets… → search Device Batteries.

iPhone and iPad batteries also need Homebrew and: brew install libimobiledevice
Permissions are explained at https://github.com/dhruvil1808/MacExtras/blob/main/docs/permissions.md
EOF

rm -f "$DMG"
hdiutil create -quiet -volname "MacExtras $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO "$DMG"
hdiutil verify -quiet "$DMG"
echo "Made $DMG ($(du -h "$DMG" | cut -f1 | xargs))"

if [[ ${1:-} == --upload ]]; then
  cp "$DMG" "$STAGE/MacExtras.dmg"
  gh release upload "v$VERSION" "$STAGE/MacExtras.dmg" --clobber
  echo "Uploaded to the release v$VERSION"
fi

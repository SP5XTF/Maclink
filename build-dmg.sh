#!/bin/bash
# Buduje Maclink.app i pakuje ją w obraz dysku Maclink-<wersja>.dmg.
#
# Do dystrybucji poza własnym komputerem aplikacja powinna być podpisana
# certyfikatem Developer ID i poświadczona notarialnie przez Apple:
#   DEVELOPER_ID="Developer ID Application: Imię Nazwisko (TEAMID)" \
#   NOTARY_PROFILE=maclink ./build-dmg.sh
# gdzie profil tworzy się raz poleceniem:
#   xcrun notarytool store-credentials maclink --apple-id ... --team-id ...
set -euo pipefail
cd "$(dirname "$0")"

NO_OPEN=1 NO_DMG=1 ./build-app.sh

VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' build/Maclink.app/Contents/Info.plist)"
DMG="build/Maclink-${VERSION}.dmg"
STAGE="build/dmg"

rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
cp -R build/Maclink.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"

hdiutil create -volname "Maclink ${VERSION}" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
rm -rf "$STAGE"

if [ -n "${DEVELOPER_ID:-}" ]; then
    codesign --force --timestamp --sign "$DEVELOPER_ID" "$DMG"
fi
if [ -n "${NOTARY_PROFILE:-}" ]; then
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
fi

echo "Gotowe: $(pwd)/$DMG"

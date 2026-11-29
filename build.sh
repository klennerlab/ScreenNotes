#!/bin/bash
# Baut ScreenNotes.app (Universal: Apple Silicon + Intel) – braucht nur die Xcode Command Line Tools.
#   ./build.sh          → build/ScreenNotes.app + build/ScreenNotes.zip
#   ./build.sh install  → zusätzlich nach /Applications kopieren und starten
#   ./build.sh release  → mit Developer ID signieren, bei Apple notarisieren (keine Warnung beim Öffnen)
#                         einmalig vorher: xcrun notarytool store-credentials screennotes \
#                           --apple-id <apple-id> --team-id <TEAM> --password <app-spezifisches-passwort>
set -euo pipefail
cd "$(dirname "$0")"

APP=build/ScreenNotes.app
rm -rf build && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos13.0" \
    -Xlinker -dead_strip Sources/*.swift -o "build/ScreenNotes-$arch"
done
lipo -create build/ScreenNotes-arm64 build/ScreenNotes-x86_64 -output "$APP/Contents/MacOS/ScreenNotes"
rm build/ScreenNotes-arm64 build/ScreenNotes-x86_64
strip -x "$APP/Contents/MacOS/ScreenNotes" 2>/dev/null || true

cp Resources/Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
if [[ "${1:-}" == "release" ]]; then
  IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | grep -o '"Developer ID Application[^"]*"' | head -1 | tr -d '"')}"
  [[ -z "$IDENTITY" ]] && { echo "✗ Kein 'Developer ID Application'-Zertifikat gefunden"; exit 1; }
  codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
  codesign --verify --strict "$APP"
  (cd build && ditto -c -k --keepParent ScreenNotes.app notarize.zip)
  echo "… notarisiere bei Apple (dauert meist 1–5 Minuten)"
  xcrun notarytool submit build/notarize.zip --keychain-profile "${NOTARY_PROFILE:-screennotes}" --wait
  xcrun stapler staple "$APP"
  rm build/notarize.zip
  spctl --assess --type execute -vv "$APP"
else
  codesign --force --sign - "$APP" >/dev/null
fi

(cd build && ditto -c -k --keepParent ScreenNotes.app ScreenNotes.zip)
echo "✓ $(du -sh "$APP" | cut -f1) App, $(du -h build/ScreenNotes.zip | cut -f1) Download → build/"

if [[ "${1:-}" == "install" ]]; then
  pkill -x ScreenNotes 2>/dev/null && sleep 0.5 || true
  rm -rf /Applications/ScreenNotes.app
  cp -R "$APP" /Applications/
  open /Applications/ScreenNotes.app
  echo "✓ installiert in /Applications"
fi

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="$PWD/build"
mkdir -p "$out"
stage=$(mktemp -d "$out/stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT
xcodebuild -project AuroraOS.xcodeproj -scheme AuroraOS -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$stage/dd" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
mkdir "$stage/Payload"
ditto "$stage/dd/Build/Products/Release-iphoneos/AuroraOS.app" "$stage/Payload/AuroraOS.app"
cd "$stage"
# Preserve executable permissions and the standard iOS payload layout.
zip -qry AuroraOS.ipa Payload
unzip -tq AuroraOS.ipa
unzip -q AuroraOS.ipa -d check
app=check/Payload/AuroraOS.app
plutil -lint "$app/Info.plist"
test "$(plutil -extract CFBundleExecutable raw "$app/Info.plist")" = AuroraOS
test "$(plutil -extract DTPlatformName raw "$app/Info.plist")" = iphoneos
exe="$app/AuroraOS"
test -x "$exe"
file "$exe" | grep 'Mach-O 64-bit executable arm64'
xcrun lipo "$exe" -verify_arch arm64
xcrun vtool -show-build "$exe" | tee platform.txt
grep -E 'platform[[:space:]]+IOS[[:space:]]*$' platform.txt
test -s "$app/Assets.car"
cmp "$app/index.html" "$OLDPWD/AuroraOS/index.html"
test ! -e "$app/embedded.mobileprovision"
if codesign -d "$app" 2>/dev/null; then echo "Unexpected signature"; exit 1; fi
shasum -a 256 AuroraOS.ipa > AuroraOS.ipa.sha256
mv AuroraOS.ipa AuroraOS.ipa.sha256 "$out/"

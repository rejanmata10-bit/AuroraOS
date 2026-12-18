#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
TEAM="${1:?Pass an Apple Developer team ID}"
BUNDLE="${2:?Pass your unique bundle identifier}"
command -v xcodebuild >/dev/null || { echo "Run this on a Mac with Xcode."; exit 1; }
mkdir -p build
xcodebuild -project AuroraOS.xcodeproj -scheme AuroraOS -configuration Release -destination 'generic/platform=iOS' -archivePath "$PWD/build/AuroraOS.xcarchive" DEVELOPMENT_TEAM="$TEAM" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE" -allowProvisioningUpdates archive
cat > build/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>method</key><string>development</string><key>teamID</key><string>$TEAM</string><key>signingStyle</key><string>automatic</string></dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$PWD/build/AuroraOS.xcarchive" -exportPath "$PWD/build/IPA" -exportOptionsPlist "$PWD/build/ExportOptions.plist" -allowProvisioningUpdates
echo "Exported IPA: build/IPA/"

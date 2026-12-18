#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
xcodegen generate
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
build_target() {
  xcodebuild -quiet -project IRIS.xcodeproj -scheme "$1" -configuration Release \
    -destination "generic/platform=$2" -derivedDataPath "$out/build" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
}
build_target IRIS iOS
build_target IRISWatch watchOS
products="$out/build/Build/Products"
app="$out/Payload/IRIS.app"
watch="$app/Watch/IRISWatch.app"
mkdir -p "$out/Payload"
ditto "$products/Release-iphoneos/IRIS.app" "$app"
mkdir -p "$app/Watch"
ditto "$products/Release-watchos/IRISWatch.app" "$watch"
test -x "$app/IRIS"
test -x "$watch/IRISWatch"
plutil -extract NSCameraUsageDescription raw "$app/Info.plist"
host=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
test "$host" = "$(plutil -extract WKCompanionAppBundleIdentifier raw "$watch/Info.plist")"
test "$host.watchkitapp" = "$(plutil -extract CFBundleIdentifier raw "$watch/Info.plist")"
test "$(plutil -extract WKApplication raw "$watch/Info.plist")" = true
ditto -c -k --keepParent "$out/Payload" "$out/IRIS-unsigned.ipa"
unzip -tq "$out/IRIS-unsigned.ipa"
mv "$out/IRIS-unsigned.ipa" .
shasum -a 256 IRIS-unsigned.ipa > IRIS-unsigned.sha256

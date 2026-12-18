#!/bin/zsh
#
#  release.sh — builds Zipure for distribution.
#
#  Copyright © 2026 tedem. Licensed under the MIT License.
#
#  Usage:
#    scripts/release.sh dmg        # Developer ID signed, notarized DMG (for tedem.dev)
#    scripts/release.sh appstore   # App Store package (.pkg), ready for Transporter
#    scripts/release.sh all        # both (default)
#
#  Options (environment variables):
#    NOTARY_PROFILE=name   notarytool keychain profile (default: ZipureNotary)
#    SKIP_NOTARIZE=1       signed DMG without notarization, for a quick local check
#    UPLOAD=1              upload the App Store build to App Store Connect directly
#
#  Requirements:
#    DMG:       a "Developer ID Application" certificate, and notarization credentials
#               stored once with:
#                 xcrun notarytool store-credentials ZipureNotary \
#                   --apple-id <apple-id> --team-id B5R62T563H --password <app-specific-password>
#    App Store: "Apple Distribution" and "Mac Installer Distribution" certificates (Xcode
#               creates them with automatic signing), and the app record in App Store Connect.
#
#  Before each release, raise the version (MARKETING_VERSION) and build number
#  (CURRENT_PROJECT_VERSION) in Xcode: App Store Connect refuses a build number twice.
#
set -euo pipefail

ROOT=${0:A:h:h}
NAME=Zipure
TARGET=${1:-all}
NOTARY_PROFILE=${NOTARY_PROFILE:-ZipureNotary}
BUILD=$ROOT/build/release
ARCHIVE=$BUILD/$NAME.xcarchive

case $TARGET in
    dmg | appstore | all) ;;
    *) print -u2 "Usage: $0 [dmg|appstore|all]"; exit 64 ;;
esac

cd "$ROOT"

step() { print -P "%F{cyan}==>%f %B$1%b" }

step "Running engine tests"
swift test --package-path Packages/ZipureKit

step "Archiving (Release)"
rm -rf "$BUILD"
mkdir -p "$BUILD"
xcodebuild archive \
    -project "$NAME.xcodeproj" \
    -scheme "$NAME" \
    -configuration Release \
    -destination "generic/platform=macOS" \
    -archivePath "$ARCHIVE" \
    -allowProvisioningUpdates \
    -quiet

VERSION=$(/usr/libexec/PlistBuddy -c "Print :ApplicationProperties:CFBundleShortVersionString" "$ARCHIVE/Info.plist")
BUILD_NUMBER=$(/usr/libexec/PlistBuddy -c "Print :ApplicationProperties:CFBundleVersion" "$ARCHIVE/Info.plist")
step "Version $VERSION ($BUILD_NUMBER)"

release_dmg() {
    local export=$BUILD/developer-id
    step "Exporting with Developer ID"
    xcodebuild -exportArchive \
        -archivePath "$ARCHIVE" \
        -exportOptionsPlist scripts/ExportOptions-DeveloperID.plist \
        -exportPath "$export" \
        -allowProvisioningUpdates \
        -quiet

    local app=$export/$NAME.app
    local dmg=$BUILD/$NAME-$VERSION.dmg

    step "Checking the signature"
    codesign --verify --deep --strict --verbose=2 "$app"
    codesign -d --entitlements - "$app" 2>/dev/null | grep -q "com.apple.security.app-sandbox"
    codesign -dv "$app" 2>&1 | grep -q "flags=.*runtime"

    step "Creating ${dmg:t}"
    local staging=$BUILD/dmg
    mkdir -p "$staging"
    cp -R "$app" "$staging/"
    ln -s /Applications "$staging/Applications"
    hdiutil create -volname "$NAME $VERSION" -srcfolder "$staging" -fs HFS+ -format UDZO -ov "$dmg" -quiet
    codesign --sign "Developer ID Application" --timestamp "$dmg"

    if [[ -n ${SKIP_NOTARIZE:-} ]]; then
        step "Skipping notarization"
    else
        step "Notarizing (this can take a few minutes)"
        xcrun notarytool submit "$dmg" --keychain-profile "$NOTARY_PROFILE" --wait
        xcrun stapler staple "$dmg"
        xcrun stapler validate "$dmg"
        spctl --assess --type open --context context:primary-signature --verbose "$dmg"
    fi

    step "DMG ready: $dmg"
}

release_appstore() {
    local export=$BUILD/app-store
    local options=$BUILD/ExportOptions-AppStore.plist
    cp scripts/ExportOptions-AppStore.plist "$options"
    if [[ -n ${UPLOAD:-} ]]; then
        /usr/libexec/PlistBuddy -c "Set :destination upload" "$options"
        step "Exporting and uploading to App Store Connect"
    else
        step "Exporting for the App Store"
    fi

    xcodebuild -exportArchive \
        -archivePath "$ARCHIVE" \
        -exportOptionsPlist "$options" \
        -exportPath "$export" \
        -allowProvisioningUpdates \
        -quiet

    if [[ -n ${UPLOAD:-} ]]; then
        step "Uploaded. Finish the submission in App Store Connect."
    else
        step "App Store package ready in $export — upload it with Transporter."
    fi
}

[[ $TARGET == dmg || $TARGET == all ]] && release_dmg
[[ $TARGET == appstore || $TARGET == all ]] && release_appstore
step "Done"

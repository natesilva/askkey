#!/bin/zsh
set -euo pipefail

cd ${0:A:h:h}

: ${ASKKEY_TEAM_ID:?} ${ASKKEY_RELEASE_ID:?}

case ${1:-} in
  dev)
    name=askkey-dev
    : ${ASKKEY_DEV_ID:?} ${ASKKEY_DEV_PROFILE:?} ${ASKKEY_DEV_IDENTITY:?}
    if [[ ${ASKKEY_DEV_ID:l} == ${ASKKEY_RELEASE_ID:l} ]]; then
      echo "bundle.sh: a development build must not use the release access group ($ASKKEY_RELEASE_ID)" >&2
      exit 1
    fi
    identifier=$ASKKEY_DEV_ID
    profile=$ASKKEY_DEV_PROFILE
    identity=$ASKKEY_DEV_IDENTITY
    timestamp=--timestamp=none
    architectures=()
    feed=
    ;;
  release)
    name=askkey
    : ${ASKKEY_RELEASE_PROFILE:?} ${ASKKEY_RELEASE_IDENTITY:?}
    identifier=$ASKKEY_RELEASE_ID
    profile=$ASKKEY_RELEASE_PROFILE
    identity=$ASKKEY_RELEASE_IDENTITY
    timestamp=--timestamp
    architectures=(--arch arm64 --arch x86_64)
    feed=${ASKKEY_FEED_URL:-}
    if [[ -n $feed && -z ${ASKKEY_UPDATE_PUBLIC_KEY:-} ]]; then
      echo "bundle.sh: ASKKEY_FEED_URL is set, but ASKKEY_UPDATE_PUBLIC_KEY is empty" >&2
      exit 1
    fi
    ;;
  *)
    echo "usage: bundle.sh dev|release" >&2
    exit 64
    ;;
esac

app=build/$name.app
access_group=$ASKKEY_TEAM_ID.$identifier

# Without this the linker records the deployment target as the SDK version, and macOS gives the
# window the appearance of the deployment target instead of the appearance of the current SDK.
deployment=$(sed -n 's/.*\.macOS(\.v\([0-9][0-9]*\)).*/\1.0/p' Package.swift)
: ${deployment:?}
sdk=$(xcrun --sdk macosx --show-sdk-version)

# The window and the command line are the same program. Delayed initialization keeps the code of
# Sparkle out of the command line, because only the window calls it.
swift build -c release $architectures --product askkey \
  -Xlinker -platform_version -Xlinker macos -Xlinker $deployment -Xlinker $sdk \
  -Xlinker -delay_framework -Xlinker Sparkle \
  -Xlinker -rpath -Xlinker @executable_path/../Frameworks

rm -rf $app
mkdir -p $app/Contents/MacOS $app/Contents/Resources $app/Contents/Frameworks
bin=$(swift build -c release $architectures --show-bin-path)
cp "$bin/askkey" $app/Contents/MacOS/askkey-app
ln -s askkey-app $app/Contents/MacOS/askkey

# Only sandboxed apps use the XPC services of Sparkle.
sparkle=$app/Contents/Frameworks/Sparkle.framework
ditto "$bin/Sparkle.framework" $sparkle
rm -r $sparkle/XPCServices $sparkle/Versions/B/XPCServices

version=$($app/Contents/MacOS/askkey --version)
cp $profile $app/Contents/embedded.provisionprofile
cp -R Resources/en.lproj Resources/skills $app/Contents/Resources/

# actool renders the icon for every size from the layers in the Icon Composer file. It writes
# Assets.car for macOS 26 and later, and AppIcon.icns for the earlier releases in the deployment target.
icons=build/AppIcon
rm -rf $icons
mkdir -p $icons
xcrun actool --compile $icons --platform macosx --minimum-deployment-target $deployment \
  --app-icon AppIcon --output-partial-info-plist $icons/Info.plist Resources/AppIcon.icon \
  >/dev/null
cp -R $icons/Assets.car $icons/AppIcon.icns $app/Contents/Resources/

plist=$app/Contents/Info.plist
plutil -create xml1 $plist
plutil -insert CFBundleDevelopmentRegion -string en $plist
plutil -insert CFBundleIdentifier -string $identifier $plist
plutil -insert CFBundleName -string $name $plist
plutil -insert CFBundleExecutable -string askkey-app $plist
plutil -insert CFBundleIconFile -string AppIcon $plist
plutil -insert CFBundleIconName -string AppIcon $plist
plutil -insert CFBundlePackageType -string APPL $plist
plutil -insert CFBundleShortVersionString -string $version $plist
plutil -insert CFBundleVersion -string $(git rev-list --count HEAD) $plist
plutil -insert LSMinimumSystemVersion -string $deployment $plist
if [[ -n $feed ]]; then
  plutil -insert SUFeedURL -string $feed $plist
  plutil -insert SUPublicEDKey -string $ASKKEY_UPDATE_PUBLIC_KEY $plist
  plutil -insert SUEnableAutomaticChecks -bool true $plist
  plutil -insert SUVerifyUpdateBeforeExtraction -bool true $plist
  plutil -insert SURequireSignedFeed -bool true $plist
  # Without this, Sparkle accepts a feed without a valid signature 20 days after the first failure.
  plutil -insert SUSignedFeedFailureExpirationInterval -integer 0 $plist
  plutil -insert SUAllowsPackageUpdates -bool false $plist
fi

entitlements=build/$name.entitlements
plutil -create xml1 $entitlements
plutil -insert 'com\.apple\.application-identifier' -string $access_group $entitlements
plutil -insert 'com\.apple\.developer\.team-identifier' -string $ASKKEY_TEAM_ID $entitlements
plutil -insert keychain-access-groups -json "[\"$access_group\"]" $entitlements

for code in $sparkle/Versions/B/Autoupdate $sparkle/Versions/B/Updater.app $sparkle; do
  codesign --force --options runtime $timestamp --sign "$identity" $code
done
codesign --force --options runtime $timestamp \
  --sign "$identity" --entitlements $entitlements $app
codesign --verify --strict --deep --verbose=2 $app
$app/Contents/MacOS/askkey --skill | cmp - Resources/skills/askkey/SKILL.md

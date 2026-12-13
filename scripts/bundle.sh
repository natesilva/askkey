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
    ;;
  release)
    name=askkey
    : ${ASKKEY_RELEASE_PROFILE:?} ${ASKKEY_RELEASE_IDENTITY:?}
    identifier=$ASKKEY_RELEASE_ID
    profile=$ASKKEY_RELEASE_PROFILE
    identity=$ASKKEY_RELEASE_IDENTITY
    timestamp=--timestamp
    architectures=(--arch arm64 --arch x86_64)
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
sdk=$(xcrun --show-sdk-version)

swift build -c release $architectures --product askkey \
  -Xlinker -platform_version -Xlinker macos -Xlinker $deployment -Xlinker $sdk

rm -rf $app
mkdir -p $app/Contents/MacOS $app/Contents/Resources
bin=$(swift build -c release $architectures --show-bin-path)
cp "$bin/askkey" $app/Contents/MacOS/askkey-app
ln -s askkey-app $app/Contents/MacOS/askkey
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

entitlements=build/$name.entitlements
plutil -create xml1 $entitlements
plutil -insert 'com\.apple\.application-identifier' -string $access_group $entitlements
plutil -insert 'com\.apple\.developer\.team-identifier' -string $ASKKEY_TEAM_ID $entitlements
plutil -insert keychain-access-groups -json "[\"$access_group\"]" $entitlements

codesign --force --options runtime $timestamp \
  --sign "$identity" --entitlements $entitlements $app
codesign --verify --strict --verbose=2 $app
$app/Contents/MacOS/askkey --skill | cmp - Resources/skills/askkey/SKILL.md

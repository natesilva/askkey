#!/bin/zsh
set -euo pipefail

cd ${0:A:h:h}

if [[ ${1:-} != dev ]]; then
  echo "usage: bundle.sh dev" >&2
  exit 64
fi

: ${ASKKEY_TEAM_ID:?} ${ASKKEY_RELEASE_ID:?} ${ASKKEY_DEV_ID:?} ${ASKKEY_DEV_PROFILE:?} ${ASKKEY_DEV_IDENTITY:?}

if [[ ${ASKKEY_DEV_ID:l} == ${ASKKEY_RELEASE_ID:l} ]]; then
  echo "bundle.sh: a development build must not use the release access group ($ASKKEY_RELEASE_ID)" >&2
  exit 1
fi

name=askkey-dev
app=build/$name.app
access_group=$ASKKEY_TEAM_ID.$ASKKEY_DEV_ID

swift build -c release --product askkey

rm -rf $app
mkdir -p $app/Contents/MacOS $app/Contents/Resources
cp "$(swift build -c release --show-bin-path)/askkey" $app/Contents/MacOS/askkey
cp $ASKKEY_DEV_PROFILE $app/Contents/embedded.provisionprofile

plist=$app/Contents/Info.plist
plutil -create xml1 $plist
plutil -insert CFBundleIdentifier -string $ASKKEY_DEV_ID $plist
plutil -insert CFBundleName -string $name $plist
plutil -insert CFBundleExecutable -string askkey $plist
plutil -insert CFBundlePackageType -string APPL $plist
plutil -insert LSMinimumSystemVersion -string 15.0 $plist
plutil -insert LSUIElement -bool true $plist
if [[ -f Resources/AppIcon.icns ]]; then
  cp Resources/AppIcon.icns $app/Contents/Resources/
  plutil -insert CFBundleIconFile -string AppIcon $plist
fi

entitlements=build/$name.entitlements
plutil -create xml1 $entitlements
plutil -insert 'com\.apple\.application-identifier' -string $access_group $entitlements
plutil -insert 'com\.apple\.developer\.team-identifier' -string $ASKKEY_TEAM_ID $entitlements
plutil -insert keychain-access-groups -json "[\"$access_group\"]" $entitlements

codesign --force --options runtime --timestamp=none \
  --sign "$ASKKEY_DEV_IDENTITY" --entitlements $entitlements $app
codesign --verify --strict $app

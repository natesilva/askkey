#!/bin/zsh
set -euo pipefail

cd ${0:A:h:h}

: ${ASKKEY_NOTARY_PROFILE:?}

rm -rf dist
swift test
scripts/bundle.sh release

app=build/askkey.app
program=$app/Contents/MacOS/askkey
lipo $program -verify_arch arm64
lipo $program -verify_arch x86_64
version=$(plutil -extract CFBundleShortVersionString raw $app/Contents/Info.plist)

work=$(mktemp -d)
trap 'rm -rf $work' EXIT
ditto -c -k --keepParent $app $work/askkey.zip
result=$(xcrun notarytool submit $work/askkey.zip \
  --keychain-profile $ASKKEY_NOTARY_PROFILE --wait --output-format json)
verdict=$(plutil -extract status raw - <<<$result)
if [[ $verdict != Accepted ]]; then
  id=$(plutil -extract id raw - <<<$result)
  echo "release.sh: notarization status is $verdict. Read the log with:" >&2
  echo "  xcrun notarytool log $id --keychain-profile $ASKKEY_NOTARY_PROFILE" >&2
  exit 1
fi

xcrun stapler staple $app
xcrun stapler validate $app
spctl --assess --type execute --verbose $app

mkdir dist
ditto -c -k --keepParent $app dist/askkey-$version.zip
shasum -a 256 dist/askkey-$version.zip

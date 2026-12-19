#!/bin/zsh
set -euo pipefail

cd ${0:A:h:h}

: ${ASKKEY_NOTARY_PROFILE:?}

fail() {
  echo "release.sh: $1" >&2
  exit 1
}

version=$(sed -n 's/.*version: "\([0-9][0-9.]*\)".*/\1/p' Sources/askkey/AskKeyCommand.swift)
: ${version:?}
tag=v$version

git fetch --quiet origin main --tags
[[ -z $(git status --porcelain) ]] || fail "the working tree has uncommitted or untracked changes."
commit=$(git rev-parse HEAD)
[[ $commit == $(git rev-parse origin/main) ]] || fail "HEAD is not the tip of origin/main. Push or merge first."
git rev-parse -q --verify refs/tags/$tag >/dev/null && fail "the tag $tag exists locally. Raise the version."
git ls-remote --exit-code --tags origin refs/tags/$tag >/dev/null 2>&1 && fail "the tag $tag exists on the remote. Raise the version."
gh auth status >/dev/null 2>&1 || fail "gh is not authenticated. Run 'gh auth login'."

rm -rf dist
swift test
scripts/bundle.sh release

app=build/askkey.app
program=$app/Contents/MacOS/askkey-app
lipo $program -verify_arch arm64
lipo $program -verify_arch x86_64
built_version=$(plutil -extract CFBundleShortVersionString raw $app/Contents/Info.plist)
[[ $built_version == $version ]] || fail "the built version $built_version differs from $version in AskKeyCommand.swift."

work=$(mktemp -d)
trap 'rm -rf $work' EXIT
ditto -c -k --keepParent --norsrc $app $work/askkey.zip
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

zip=$work/askkey-$version.zip
ditto -c -k --keepParent --norsrc $app $zip
mkdir $work/check
unzip -q $zip -d $work/check
spctl --assess --type execute --verbose $work/check/askkey.app
mkdir dist
mv $zip dist/
shasum -a 256 dist/askkey-$version.zip

gh release create $tag dist/askkey-$version.zip --target $commit --title "askkey $version" --generate-notes

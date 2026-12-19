#!/bin/zsh
set -euo pipefail

cd ${0:A:h:h}

: ${ASKKEY_NOTARY_PROFILE:?} ${ASKKEY_FEED_URL:?} ${ASKKEY_UPDATE_PUBLIC_KEY:?} ${ASKKEY_UPDATE_KEY_ACCOUNT:?}

fail() {
  echo "release.sh: $1" >&2
  exit 1
}

# Prints the text of the feed entries that the XPath expression selects, one entry on each line.
feed_values() {
  xmllint --xpath "$2" $1 2>/dev/null || true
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

work=$(mktemp -d)
trap 'rm -rf $work' EXIT

pages=$work/pages
remote=$(git remote get-url origin)
git clone --quiet --branch gh-pages --single-branch $remote $pages || fail "cannot clone the gh-pages branch, which holds the update feed."
[[ -f $pages/appcast.xml ]] || fail "the gh-pages branch has no appcast.xml."
build=$(git rev-list --count HEAD)
published=$(feed_values $pages/appcast.xml "//*[local-name()='version']/text()" | sort -n | tail -1)
(( build > ${published:-0} )) || fail "the build number $build is not higher than $published, the highest one in the update feed."

swift package resolve
sparkle=.build/artifacts/sparkle/Sparkle/bin
public_key=$($sparkle/generate_keys --account $ASKKEY_UPDATE_KEY_ACCOUNT -p) || fail "the update signing key '$ASKKEY_UPDATE_KEY_ACCOUNT' is not in the keychain."
[[ $public_key == $ASKKEY_UPDATE_PUBLIC_KEY ]] || fail "the update signing key in the keychain does not match ASKKEY_UPDATE_PUBLIC_KEY."

rm -rf dist
swift test
scripts/bundle.sh release

app=build/askkey.app
program=$app/Contents/MacOS/askkey-app
lipo $program -verify_arch arm64
lipo $program -verify_arch x86_64
built_version=$(plutil -extract CFBundleShortVersionString raw $app/Contents/Info.plist)
[[ $built_version == $version ]] || fail "the built version $built_version differs from $version in AskKeyCommand.swift."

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

# The feed is signed before the release exists, so a signing failure publishes nothing. It is
# pushed after the release exists, so it never lists a zip that cannot be downloaded.
repository=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
feed=$work/feed
mkdir $feed
cp dist/askkey-$version.zip $pages/appcast.xml $feed
$sparkle/generate_appcast --account $ASKKEY_UPDATE_KEY_ACCOUNT \
  --download-url-prefix https://github.com/$repository/releases/download/$tag/ $feed
entry="//item[*[local-name()='version']='$build' and *[local-name()='shortVersionString']='$version']"
[[ -n $(feed_values $feed/appcast.xml "$entry/enclosure/@*[local-name()='edSignature']") ]] || fail "the update feed has no signed entry for $version ($build)."
$sparkle/sign_update --account $ASKKEY_UPDATE_KEY_ACCOUNT --verify $feed/appcast.xml || fail "the update feed is not signed."
cp $feed/appcast.xml dist/appcast.xml

gh release create $tag dist/askkey-$version.zip --target $commit --title "askkey $version" --generate-notes

cp dist/appcast.xml $pages/appcast.xml
git -C $pages add appcast.xml
git -C $pages commit --quiet -m "chore(appcast): add $version"
if ! git -C $pages push --quiet origin gh-pages; then
  echo "release.sh: the GitHub release $tag exists, but the update feed is not published. Run:" >&2
  echo "  git clone --branch gh-pages $remote build/pages && cp dist/appcast.xml build/pages/ && git -C build/pages commit -am 'chore(appcast): add $version' && git -C build/pages push" >&2
  exit 1
fi
echo "released $tag. The update feed is at $ASKKEY_FEED_URL in a few minutes."

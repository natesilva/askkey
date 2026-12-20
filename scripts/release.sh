#!/bin/zsh
set -euo pipefail

cd ${0:A:h:h}

: ${ASKKEY_NOTARY_PROFILE:?} ${ASKKEY_FEED_URL:?} ${ASKKEY_UPDATE_PUBLIC_KEY:?} ${ASKKEY_UPDATE_KEY_ACCOUNT:?}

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

work=$(mktemp -d)
trap 'rm -rf $work' EXIT

pages=$work/pages
git clone --quiet --branch gh-pages --single-branch $(git remote get-url origin) $pages || fail "cannot clone the gh-pages branch, which holds the update feed."
[[ -f $pages/appcast.xml ]] || fail "the gh-pages branch has no appcast.xml."
build=$(git rev-list --count HEAD)
conflicts="//*[local-name()='version'][not(. < $build)]"
count=$(xmllint --xpath "count($conflicts)" $pages/appcast.xml) || fail "cannot read the update feed."
[[ $count == 0 ]] || fail "the build number $build is not higher than $(xmllint --xpath "string($conflicts)" $pages/appcast.xml), which is in the update feed."

swift package --force-resolved-versions resolve || fail "Package.resolved does not match Package.swift."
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
scripts/check-security.sh $app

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

# The rehearsal signs the feed before the release exists, so a signing failure publishes nothing.
# The feed is pushed after the release exists, so it never lists a zip that cannot be downloaded.
scripts/publish-feed.sh --dry-run dist/askkey-$version.zip

# The cask rehearsal checks the tap before the release and feed exist.
scripts/publish-cask.sh --dry-run dist/askkey-$version.zip

gh release create $tag dist/askkey-$version.zip --target $commit --title "askkey $version" --generate-notes

if ! scripts/publish-feed.sh dist/askkey-$version.zip; then
  echo "release.sh: the GitHub release $tag exists, but the update feed is not published. Run:" >&2
  echo "  mise exec -- scripts/publish-feed.sh dist/askkey-$version.zip" >&2
  exit 1
fi

if ! scripts/publish-cask.sh dist/askkey-$version.zip; then
  echo "release.sh: the GitHub release $tag and the update feed exist, but the Homebrew cask is not updated. Run:" >&2
  echo "  mise exec -- scripts/publish-cask.sh dist/askkey-$version.zip" >&2
  exit 1
fi
echo "released $tag. The update feed is at $ASKKEY_FEED_URL in a few minutes, and the Homebrew cask lists $version."

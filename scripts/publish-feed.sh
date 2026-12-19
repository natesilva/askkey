#!/bin/zsh
# Adds the release zip to the latest update feed on gh-pages. It can run again after a failure.
set -euo pipefail

cd ${0:A:h:h}

: ${ASKKEY_UPDATE_KEY_ACCOUNT:?}

fail() {
  echo "publish-feed.sh: $1" >&2
  exit 1
}

dry_run=
if [[ ${1:-} == --dry-run ]]; then
  dry_run=1
  shift
fi
[[ $# == 1 && -f $1 ]] || fail "usage: publish-feed.sh [--dry-run] askkey-<version>.zip"
zip=$1

work=$(mktemp -d)
trap 'rm -rf $work' EXIT

unzip -p $zip askkey.app/Contents/Info.plist > $work/Info.plist
version=$(plutil -extract CFBundleShortVersionString raw $work/Info.plist)
build=$(plutil -extract CFBundleVersion raw $work/Info.plist)

pages=$work/pages
git clone --quiet --branch gh-pages --single-branch $(git remote get-url origin) $pages
repository=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
sparkle=.build/artifacts/sparkle/Sparkle/bin
feed=$work/feed
mkdir $feed
cp $zip $feed/askkey-$version.zip
cp $pages/appcast.xml $feed
$sparkle/generate_appcast --account $ASKKEY_UPDATE_KEY_ACCOUNT \
  --download-url-prefix https://github.com/$repository/releases/download/v$version/ $feed

entry="//item[*[local-name()='version']='$build' and *[local-name()='shortVersionString']='$version']"
signature=$(xmllint --xpath "string($entry/enclosure/@*[local-name()='edSignature'])" $feed/appcast.xml)
[[ -n $signature ]] || fail "the update feed has no signed entry for $version ($build)."
$sparkle/sign_update --account $ASKKEY_UPDATE_KEY_ACCOUNT --verify $feed/appcast.xml || fail "the update feed is not signed."

cp $feed/appcast.xml $pages/appcast.xml
git -C $pages add appcast.xml
if git -C $pages diff --cached --quiet; then
  echo "the update feed already lists $version ($build)."
  exit
fi
git -C $pages commit --quiet -m "chore(appcast): add $version"
[[ -n $dry_run ]] || git -C $pages push --quiet origin gh-pages

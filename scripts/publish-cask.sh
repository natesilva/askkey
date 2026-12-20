#!/bin/zsh
# Updates the askkey cask in the Homebrew tap. It can run again after a failure.
set -euo pipefail

cd ${0:A:h:h}

tap_url=${ASKKEY_TAP_URL:-git@github.com:natesilva/homebrew-tap.git}
tap_branch=${ASKKEY_TAP_BRANCH:-main}

fail() {
  echo "publish-cask.sh: $1" >&2
  exit 1
}

dry_run=
if [[ ${1:-} == --dry-run ]]; then
  dry_run=1
  shift
fi
[[ $# == 1 && -f $1 ]] || fail "usage: publish-cask.sh [--dry-run] askkey-<version>.zip"
zip=$1

work=$(mktemp -d)
trap 'rm -rf $work' EXIT

unzip -p $zip askkey.app/Contents/Info.plist > $work/Info.plist
version=$(plutil -extract CFBundleShortVersionString raw $work/Info.plist)
sha256=$(shasum -a 256 $zip | awk '{ print $1 }')
[[ -n $version && -n $sha256 ]] || fail "cannot read the version and SHA-256 of $zip."

tap=$work/tap
git clone --quiet --branch $tap_branch --single-branch $tap_url $tap || fail "cannot clone the Homebrew tap."
cask=$tap/Casks/askkey.rb
[[ -f $cask ]] || fail "the tap has no Casks/askkey.rb."

current_version=$(sed -n 's/^[[:space:]]*version "\([^"]*\)".*/\1/p' $cask)
current_sha256=$(sed -n 's/^[[:space:]]*sha256 "\([^"]*\)".*/\1/p' $cask)
[[ -n $current_version && -n $current_sha256 ]] || fail "the cask has no version or sha256 line."

if [[ $current_version == $version && $current_sha256 == $sha256 ]]; then
  echo "the cask already lists $version ($sha256)."
  exit
fi
[[ $current_version != $version ]] || fail "the cask version already equals $version but the SHA-256 differs."

sed -i '' -E \
  -e "s/^([[:space:]]*version )\"[^\"]*\"(.*)$/\1\"$version\"\2/" \
  -e "s/^([[:space:]]*sha256 )\"[^\"]*\"(.*)$/\1\"$sha256\"\2/" \
  $cask

git -C $tap add Casks/askkey.rb
git -C $tap commit --quiet -m "feat(cask): update askkey to $version"
git -C $tap push --quiet ${dry_run:+--dry-run} origin $tap_branch

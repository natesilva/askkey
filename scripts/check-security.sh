#!/bin/zsh
# Runs the automated checks of docs/security-checklist.md on a release build.
# The script stops at the first check that fails. It shows no approval dialog.
set -euo pipefail

cd ${0:A:h:h}

: ${ASKKEY_TEAM_ID:?} ${ASKKEY_RELEASE_ID:?} ${ASKKEY_FEED_URL:?} ${ASKKEY_UPDATE_PUBLIC_KEY:?}

# Advisories that affect every Sparkle version, or whose version range the script cannot read.
# Add an entry only after a review, and record the reason in docs/security-checklist.md.
reviewed_advisories=(GHSA-gcjm-h3jh-p2vc)

fail() {
  echo "check-security.sh: $1" >&2
  exit 1
}

pass() {
  echo "pass: $1"
}

app=${1:-build/askkey.app}
[[ -d $app ]] || fail "$app does not exist. Run 'mise run build:release'."
app=${app:A}
program=$app/Contents/MacOS/askkey-app
askkey=$app/Contents/MacOS/askkey
plist=$app/Contents/Info.plist
access_group=$ASKKEY_TEAM_ID.$ASKKEY_RELEASE_ID

work=$(mktemp -d)
forged=ASKKEY_FORGED_$$
cleanup() {
  for service in $ASKKEY_RELEASE_ID $ASKKEY_RELEASE_ID.index; do
    security delete-generic-password -s $service -a $forged >/dev/null 2>&1 || true
  done
  rm -rf $work
}
trap cleanup EXIT
trap 'exit 1' INT TERM

entitlements() {
  codesign -d --entitlements - --xml $1 2>/dev/null
}

# The two certificate fields identify a Developer ID certificate.
developer_id="anchor apple generic"
developer_id+=" and certificate 1[field.1.2.840.113635.100.6.2.6]"
developer_id+=" and certificate leaf[field.1.2.840.113635.100.6.1.13]"
developer_id+=" and certificate leaf[subject.OU] = \"$ASKKEY_TEAM_ID\""

programs=()
for file in $app/**/*(.D); do
  [[ $(file -b $file) == Mach-O* ]] && programs+=($file)
done
(( ${programs[(Ie)$program]} )) || fail "$program is not a program."
for file in $programs; do
  name=${file#$app/}
  codesign --verify --strict -R="$developer_id" $file || fail "$name has no Developer ID signature of the team $ASKKEY_TEAM_ID."
  details=$(codesign -dv --verbose=4 $file 2>&1)
  [[ $details == *flags=*runtime* ]] || fail "$name does not have the hardened runtime."
  [[ $details == *$'\n'Timestamp=* ]] || fail "$name has no secure timestamp."
  [[ $file == $program || -z $(entitlements $file) ]] || fail "$name has entitlements."
done
pass "Developer ID signature, hardened runtime, and timestamp of ${#programs} programs"

expected=$(jq -ncS --arg group $access_group --arg team $ASKKEY_TEAM_ID '{
  "com.apple.application-identifier": $group,
  "com.apple.developer.team-identifier": $team,
  "keychain-access-groups": [$group]
}')
actual=$(entitlements $app | plutil -convert json -o - - | jq -cS .)
[[ $actual == $expected ]] || fail "the entitlements of the app are $actual, not $expected."
pass "entitlements"

typeset -A settings=(
  SUFeedURL $ASKKEY_FEED_URL
  SUPublicEDKey $ASKKEY_UPDATE_PUBLIC_KEY
  SUVerifyUpdateBeforeExtraction true
  SURequireSignedFeed true
  SUSignedFeedFailureExpirationInterval 0
  SUAllowsPackageUpdates false
)
for setting expected in ${(kv)settings}; do
  actual=$(plutil -extract $setting raw $plist) || fail "Info.plist has no $setting."
  [[ $actual == $expected ]] || fail "$setting is '$actual', not '$expected'."
done
pass "update settings"

for arch in $(lipo -archs $program); do
  otool -arch $arch -l $program | awk '
    $1 == "name" { sparkle = /Sparkle/; loads += sparkle }
    $1 == "options" && sparkle && /delay-init/ { delayed++ }
    END { exit !(loads > 0 && loads == delayed) }
  ' || fail "the $arch program does not delay the loading of Sparkle."
done
# The hardened runtime ignores DYLD_PRINT_INITIALIZERS, so this check uses a copy without it.
ditto $app $work/askkey.app
codesign --force --deep --sign - $work/askkey.app 2>/dev/null
DYLD_PRINT_INITIALIZERS=1 $work/askkey.app/Contents/MacOS/askkey --version >$work/initializers 2>&1
grep -q 'running initializer' $work/initializers || fail "dyld did not print the initializers."
! grep -q Sparkle $work/initializers || fail "the command line tool runs code of Sparkle."
pass "no Sparkle code in the command line tool"

sparkle_version=$(plutil -extract CFBundleShortVersionString raw \
  $app/Contents/Frameworks/Sparkle.framework/Resources/Info.plist)
gh api --paginate 'repos/sparkle-project/Sparkle/security-advisories?per_page=100' >$work/advisories.json \
  || fail "cannot read the Sparkle advisories."
affected=$(jq -r --arg version $sparkle_version '
  def parts: split("-")[0] | split(".") | map(tonumber) | . + [0, 0, 0] | .[:3];
  def fixed: [scan("(<=?) *([0-9][0-9A-Za-z.-]*)")] | length == 1 and (.[0] as [$operator, $limit]
    | if $operator == "<" then ($version | parts) >= ($limit | parts)
      else ($version | parts) > ($limit | parts) end);
  .[] | select(.vulnerabilities == [] or any(.vulnerabilities[]; .vulnerable_version_range // "" | fixed | not))
  | .ghsa_id' $work/advisories.json)
for advisory in ${(f)affected}; do
  (( ${reviewed_advisories[(Ie)$advisory]} )) \
    || fail "$advisory can affect Sparkle $sparkle_version. See https://github.com/sparkle-project/Sparkle/security/advisories/$advisory"
done
pass "advisories for Sparkle $sparkle_version"

if grep -rnE 'NSLog|os_log|Logger\(|UserDefaults|AppStorage|SceneStorage|NSCache|URLCache|URLSession' Sources; then
  fail "the source has the cache, session, defaults, or logging calls above."
fi
grep -rq 'touchIDAuthenticationAllowableReuseDuration = 0' Sources || fail "an approval can be used again."
pass "no cache, session, defaults, or logging calls"

cat >$work/inject.c <<'C'
#include <unistd.h>
__attribute__((constructor)) static void inject(void) { write(1, "injected\n", 9); }
C
echo 'int main(void) { return 0; }' >$work/control.c
clang -dynamiclib -o $work/inject.dylib $work/inject.c
clang -o $work/control $work/control.c
[[ $(DYLD_INSERT_LIBRARIES=$work/inject.dylib $work/control) == injected ]] \
  || fail "the test library does not load into the control program."
[[ $(DYLD_INSERT_LIBRARIES=$work/inject.dylib $askkey --version 2>&1) != *injected* ]] \
  || fail "askkey loads an injected library."
pass "library injection"

exit_status=0
message=$($askkey run --env DYLD_INSERT_LIBRARIES -- /bin/ls 2>&1) || exit_status=$?
[[ $exit_status == 64 && $message == *DYLD_* ]] || fail "askkey run accepts a DYLD_ variable (status $exit_status)."
pass "askkey run refuses DYLD_ variables"

[[ -n $($askkey list) ]] || fail "askkey has no secrets on this Mac. Store one, so that the silent read has an item to find."
exit_status=0
security find-generic-password -s $ASKKEY_RELEASE_ID >/dev/null 2>&1 || exit_status=$?
[[ $exit_status == 44 ]] || fail "the security tool gives status $exit_status for the secrets, not 44."
pass "silent read"

for service in $ASKKEY_RELEASE_ID $ASKKEY_RELEASE_ID.index; do
  security add-generic-password -A -s $service -a $forged -w forged
  security find-generic-password -s $service -a $forged >/dev/null 2>&1 || fail "the forged item was not stored."
done
! $askkey list | grep -qx $forged || fail "askkey lists a forged item."
exit_status=0
$askkey get $forged >/dev/null 2>&1 || exit_status=$?
[[ $exit_status == 66 ]] || fail "askkey get gives status $exit_status for a forged item, not 66."
pass "forged items"

for bundle in ~/Applications/**/*.app(N/) /Applications/**/*.app(N/) build/*.app(N/); do
  [[ ${bundle:t} == askkey.app ]] && continue
  [[ $(entitlements $bundle) != *"<string>$access_group</string>"* ]] \
    || fail "$bundle claims the access group $access_group."
done
pass "no other app claims the release access group"

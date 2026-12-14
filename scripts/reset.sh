#!/bin/zsh
set -euo pipefail

cd ${0:A:h:h}

: ${ASKKEY_DEV_ID:?} ${ASKKEY_RELEASE_ID:?}

# A running app writes its window frame again when it quits, which would undo
# the removal below.
if pgrep -qf '/askkey(-dev)?\.app/Contents/MacOS/askkey-app$'; then
  echo "askkey is running. Quit it, then run reset again." >&2
  exit 1
fi

# A path is removed only when it is a link into an askkey app bundle. A file
# or a link that another program owns with the same name is kept.

paths=(${HOME}/.local/bin/askkey-dev ${HOME}/.local/bin/askkey ${HOME}/.local/bin/ak \
  ${HOME}/bin/askkey-dev ${HOME}/bin/askkey ${HOME}/bin/ak \
  ${HOME}/.claude/skills/askkey ${HOME}/.agents/skills/askkey ${HOME}/.hermes/skills/askkey)

removed=0
for candidate in $paths; do
  [[ -L $candidate ]] || continue
  destination=$(readlink $candidate)
  case $destination in
    */askkey-dev.app/Contents/MacOS/askkey | */askkey.app/Contents/MacOS/askkey | */askkey-dev.app/Contents/Resources/skills/askkey | */askkey.app/Contents/Resources/skills/askkey)
      if rm $candidate 2>/dev/null; then
        echo "removed $candidate"
        removed=$((removed + 1))
      else
        echo "cannot remove $candidate. Run: sudo rm $candidate" >&2
        exit 1
      fi
      ;;
  esac
done

if [[ $removed == 0 ]]; then
  echo "no askkey links found"
fi

# The window restores its size, its position, and the width of the sidebar from
# these keys. Without them the next launch uses the default size and position.
frames=("NSWindow Frame main" "NSSplitView Subview Frames main, SidebarNavigationSplitView")

for domain in $ASKKEY_DEV_ID $ASKKEY_RELEASE_ID; do
  for frame in $frames; do
    defaults read $domain "$frame" >/dev/null 2>&1 || continue
    defaults delete $domain "$frame"
    echo "removed \"$frame\" from $domain"
  done
done

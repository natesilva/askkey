#!/bin/zsh
set -euo pipefail

cd ${0:A:h:h}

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

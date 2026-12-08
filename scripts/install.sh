#!/bin/zsh
set -euo pipefail

cd ${0:A:h:h}

if [[ ${1:-} != dev ]]; then
  echo "usage: install.sh dev" >&2
  exit 64
fi

name=askkey-dev
apps=$HOME/Applications
bin=$HOME/.local/bin

mkdir -p $apps $bin
rm -rf $apps/$name.app
ditto build/$name.app $apps/$name.app
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f $apps/$name.app
ln -sfn $apps/$name.app/Contents/MacOS/askkey $bin/$name
echo "installed $bin/$name"

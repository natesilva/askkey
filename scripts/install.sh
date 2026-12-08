#!/bin/zsh
set -euo pipefail

cd ${0:A:h:h}

case ${1:-} in
  dev) name=askkey-dev ;;
  release) name=askkey ;;
  *)
    echo "usage: install.sh dev|release" >&2
    exit 64
    ;;
esac
apps=$HOME/Applications
bin=$HOME/.local/bin

mkdir -p $apps $bin
rm -rf $apps/$name.app
ditto build/$name.app $apps/$name.app
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f $apps/$name.app
ln -sfn $apps/$name.app/Contents/MacOS/askkey $bin/$name
echo "installed $bin/$name"

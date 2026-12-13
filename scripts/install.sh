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
target=$apps/$name.app/Contents/MacOS/askkey

mkdir -p $apps $bin
rm -rf $apps/$name.app
ditto build/$name.app $apps/$name.app
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f $apps/$name.app

link() {
  local link_path=$1 destination
  if [[ -L $link_path ]]; then
    destination=$(readlink $link_path)
    [[ $destination == $target ]] && return
    case $destination in
      */$name.app/Contents/MacOS/askkey)
        rm $link_path
        ln -s $target $link_path
        ;;
      *)
        echo "$link_path is used by another program and is not changed"
        ;;
    esac
  elif [[ -e $link_path ]]; then
    echo "$link_path is used by another program and is not changed"
  else
    ln -s $target $link_path
  fi
}

link $bin/$name
if [[ $name == askkey ]]; then
  link $bin/ak
fi
echo "installed $bin/$name"
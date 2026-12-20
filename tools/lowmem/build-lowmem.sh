#!/bin/bash
# メモリ 16GB 程度のマシンで Rattle のコンパイラをブートストラップする。
#   使い方: build-lowmem.sh <rattle フォルダ> [bootstrap.sh への引数...]
#   例:     build-lowmem.sh ~/rattle-3237c149-x86_64-linux/rattle 2>&1 | tee build.log
# 環境変数で調整できるもの: SLOTS (同時に動かすコンパイラの最大数, 既定 4)、
#   MIN_FREE_KIB (2 本目以降を始める空きメモリの下限, 既定 6000000 = 約 6GB)、JOBS (Stage 1 の antt 並列数, 既定 2)
set -euo pipefail
here=$(dirname "$(realpath "$0")")
rattle=$(realpath "${1:?rattle フォルダを指定してください}"); shift

# coreutils が GNU でない (Ubuntu 25.10 以降の uutils など) 場合に、gnu* コマンドを元の名前で PATH の先頭へ。
if ! ls --version 2>/dev/null | head -1 | grep -q 'GNU coreutils'; then
  if ls /usr/bin/gnuls > /dev/null 2>&1; then
    mkdir -p "$here/gnubin"
    for f in /usr/bin/gnu*; do n=${f##*/gnu}; case $n in tls*|arch) continue;; esac; ln -sf "$f" "$here/gnubin/$n"; done
    ln -sf '/usr/bin/gnu[' "$here/gnubin/["
    export PATH=$here/gnubin:$PATH
  else
    echo "warning: GNU coreutils が見つかりません (README は 8.31 以降を要求)" >&2
  fi
fi
mkdir -p "$here/slots"
export RUN_UNDER=$here/run-limited.sh SLOTS=${SLOTS:-4} MIN_FREE_KIB=${MIN_FREE_KIB:-6000000} JOBS=${JOBS:-2}
ls --version | head -1
(cd "$rattle/../antt" && rustup target add x86_64-unknown-linux-musl)
cd "$rattle"
exec ./bootstrap.sh "$@"

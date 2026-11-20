#!/usr/bin/env bash
set -euo pipefail
export THEOS="${THEOS:?Set THEOS to your Theos installation}"
source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
build_dir="$(mktemp -d "${TMPDIR:-/tmp}/ikisaku-build.XXXXXX")"
trap 'rm -rf -- "$build_dir"' EXIT

rsync -a --exclude=.theos --exclude=packages --exclude=artifacts --exclude=Resources/Info.plist "$source_dir/" "$build_dir/"
cd "$build_dir"
python3 prepare_build.py
make package FINALPACKAGE=1
mkdir -p "$source_dir/artifacts"
cp packages/com.taisen.ikisaku_*.deb "$source_dir/artifacts/"

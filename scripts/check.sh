#!/bin/bash
# 画面に何も出さず、画面の取り込みもせずに、主な動きを確かめる
# Usage: ./scripts/check.sh
set -euo pipefail

cd "$(dirname "$0")/.."
WORK="$(mktemp -d)"
# 設定の保存先は実行ファイル名で決まる。アプリの設定とは別物なので、終わったら消す
NAME="DisplayMosaicCheck"
trap 'rm -rf "${WORK}"; defaults delete "${NAME}" >/dev/null 2>&1 || true' EXIT

SOURCES=()
for file in DisplayMosaic/*.swift; do
  [ "$(basename "${file}")" = "main.swift" ] || SOURCES+=("${file}")
done

xcrun swiftc -suppress-warnings -target "$(uname -m)-apple-macos13.0" \
  -module-cache-path "${WORK}/cache" -o "${WORK}/${NAME}" \
  "${SOURCES[@]}" Checks/main.swift
"${WORK}/${NAME}"

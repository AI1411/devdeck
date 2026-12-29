#!/bin/sh
# player_data.blood が今のソースから作ったものかを、作り直して確かめる。
set -eu
cd "$(dirname "$0")/.."
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
scripts/build-player.sh "$dir/new.wasm"
python3 - "$dir/new.wasm" <<'PY'
import base64, gzip, re, sys
data = open("player_data.blood", encoding="utf-8").read()
part = lambda name: base64.b64decode(re.search(name + r': str = "([^"]*)"', data)[1])
if gzip.decompress(part("PLAYER_WASM")) != open(sys.argv[1], "rb").read() or part("REPORT_PAGE") != open("web/report.html", "rb").read():
    sys.exit("player_data.blood が古いままです。scripts/build-player.sh を実行してください")
print("ok: player_data.blood は今のソースと一致")
PY

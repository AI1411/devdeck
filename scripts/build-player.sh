#!/bin/sh
# 障害レポートの再生用の wasm と HTML を、player_data.blood に書き出す。
# 画面のコードを変えたら実行する。wasm-ld（LLVM の lld）が必要。
# 使い方: scripts/build-player.sh [wasm だけを書き出す先]
set -eu
cd "$(dirname "$0")/.."
root=$PWD
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
sources=$(ls ./*.blood | grep -v -e _tests.blood -e player_data.blood -e reportfile.blood -e main.blood -e mcpserver.blood -e plugin.blood -e package.blood)
# shellcheck disable=SC2086
cp $sources "$dir/"
cp web/exports.blood.txt "$dir/exports.blood"
symbols=$(sed -n 's/^@export(\(".*"\))$/\1/p' web/exports.blood.txt | paste -sd, -)
sed -e "s/ffi: Ffi {}/ffi: Ffi { symbols: [$symbols] }/" -e '/entry:/d' package.blood >"$dir/package.blood"
cp package.lock "$dir/"
(cd "$dir" && blood build . --target wasm32-unknown-unknown --emit cdylib --opt z -o player.wasm >&2)
if [ $# -gt 0 ]; then cp "$dir/player.wasm" "$1"; exit 0; fi
python3 - "$root" "$dir/player.wasm" <<'PY'
import base64, gzip, pathlib, sys
root = pathlib.Path(sys.argv[1])
wasm = gzip.compress(pathlib.Path(sys.argv[2]).read_bytes(), 9, mtime=0)
page = (root / "web/report.html").read_bytes()
def text(name, note, raw):
    return f'/// {note}\npub const {name}: str = "{base64.b64encode(raw).decode()}"\n'
(root / "player_data.blood").write_text(
    "/// `scripts/build-player.sh` が作る。手で直さない。\nnamespace devdeck\n\n"
    + text("PLAYER_WASM", "再生用の wasm。gzip と base64。", wasm) + "\n"
    + text("REPORT_PAGE", "`web/report.html`。base64。", page))
print(f"player.wasm.gz {len(wasm)} bytes")
PY

#!/bin/sh
# 本物の端末（tmux）で devdeck を動かし、表示と後始末を確かめる。
# 使い方: scripts/smoke.sh <devdeck の実行ファイル>
set -eu

bin=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d)
session="devdeck-smoke-$$"
trap 'tmux kill-session -t "$session" 2>/dev/null || true; rm -rf "$dir"' EXIT

# 秒数を目印にして、ほかの sleep と区別する。
cat >"$dir/devdeck.toml" <<'TOML'
[[process]]
name = "tree"
command = "sleep 7101.5 & sleep 7101.5 & echo 日本語-$((40+2)); wait"

[[process]]
name = "stubborn"
command = "trap '' TERM HUP; echo stubborn-ready; while :; do sleep 0.2; done"

[[process]]
name = "short"
command = "exit 3"

[[process]]
name = "web"
command = "exec python3 -u -m http.server 47123 --bind 127.0.0.1"
depends_on = ["step"]
ready = { http = "http://127.0.0.1:47123/" }
watch = { paths = ["src"] }

[[process]]
name = "step"
command = "sleep 0.5; echo step-done"
ready = { exit = true }

[log]
log_dir = "logs"

[test]
dir = "gosrc"

[webhook]
port = 47124
forward = "http://127.0.0.1:47123"

[mcp]

[[plugin]]
file = "shape.lua"

[[plugin]]
file = "endless.lua"
TOML
cat >"$dir/shape.lua" <<'LUA'
local seen = 0
function on_line(process, line)
  if process ~= "stubborn" then return end
  seen = seen + 1
  return (line:gsub("ready", "整形済み"))
end
function view() return { "stubborn の行 " .. seen } end
LUA
echo 'function on_line() while true do end end' >"$dir/endless.lua"
mkdir "$dir/src" "$dir/gosrc"
printf 'module example.com/smoke\n\ngo 1.21\n' >"$dir/gosrc/go.mod"
go_test() { printf 'package smoke\n\nimport "testing"\n\nfunc TestSmoke(t *testing.T) { t.%s("smoke-output") }\n' "$1" >"$dir/gosrc/a_test.go"; }
go_test Error

fail() {
    echo "失敗: $1" >&2
    tmux capture-pane -pt "$session" >&2 || true
    exit 1
}

# 画面に $1 が出るまで待つ。$2 は待つ回数（1回 0.1 秒）。
expect() {
    i=0
    while ! tmux capture-pane -pt "$session" | grep -qF -- "$1"; do
        i=$((i + 1))
        [ "$i" -lt "${2:-100}" ] || fail "「$1」が表示されない"
        sleep 0.1
    done
}

left() { ps -axo stat,args | grep -v '^Z' | grep -c 'sleep 7101\.5$' || true; }

tmux -u new-session -d -s "$session" -x 100 -y 24 \
    "cd '$dir' && '$bin'; echo EXIT=\$?; sleep 30"
expect "step の準備待ち"
expect "3/5 稼働中"
expect "日本語-42"
expect "終了 3"
[ "$(left)" = 2 ] || fail "子プロセスが起動していない"

tmux send-keys -t "$session" s
expect "停止しました"
[ "$(left)" = 0 ] || fail "停止した後に子プロセスが残っている"
tmux send-keys -t "$session" r
expect "3/5 稼働中"

# ログの検索、CPU とポートの表示、ファイルの変更での再起動。
tmux send-keys -t "$session" / 日本語 Enter
expect "検索「日本語」"
tmux send-keys -t "$session" C-p
expect "コマンドパレット"
tmux send-keys -t "$session" "web: ログ" Enter
expect "準備完了"
expect ":47123"
echo changed >"$dir/src/a.txt"
expect "ファイルが変わったため再起動します"
expect ":47123"
grep -q "step-done" "$dir/logs/step.log" || fail "ログがファイルに書かれていない"

# Go のテスト。保存すると、そのパッケージのテストが動く。
tmux send-keys -t "$session" 2
expect "まだ実行していません"
tmux send-keys -t "$session" a
expect "失敗 1" 900
expect "smoke-output"
go_test Log
expect "成功 1  失敗 0" 900
# 選んだテストの繰り返し。
tmux send-keys -t "$session" F
expect "200 回動かして、一度も失敗しませんでした" 900

# Webhook の受信と再送。47123 の web は POST に 501 を返す。
code=$(curl -s --noproxy 127.0.0.1 -o /dev/null -w '%{http_code}' -H 'Authorization: Bearer smoke-secret' \
    -H 'Content-Type: application/json' -d '{"hook":"届いた"}' http://127.0.0.1:47124/hooks/pay)
[ "$code" = 200 ] || fail "Webhook の返事が $code"
tmux send-keys -t "$session" 3
expect "POST /hooks/pay"
expect '"hook": "届いた"'
expect "Authorization: ••••"
! tmux capture-pane -pt "$session" | grep -q smoke-secret || fail "伏せるヘッダーが見えている"
tmux send-keys -t "$session" r
expect "→501"
# web は POST に必ず 501 を返すので、1件で壊れる。
tmux send-keys -t "$session" B B
expect "1 件の並びで壊れました"
expect "3 回送り直し、3 回壊れました"
[ "$(ls "$dir/.devdeck/webhooks" | wc -l)" -eq 1 ] || fail "Webhook が保存されていない"

# Lua のプラグイン。書き換えた行を画面に、元の行をファイルに出し、終わらないものは止める。
tmux send-keys -t "$session" C-p
expect "コマンドパレット"
tmux send-keys -t "$session" "stubborn: ログ" Enter
expect "stubborn-整形済み"
grep -q "stubborn-ready" "$dir/logs/stubborn.log" || fail "元のログがファイルに書かれていない"
tmux send-keys -t "$session" 5
expect "stubborn の行 1"
expect "止めました: 1回に使える量の上限"

# 巻き戻し。過去の画面では操作が効かず、戻ると今の画面になる。
tmux send-keys -t "$session" 1 b
expect "◀ 巻き戻し"
tmux send-keys -t "$session" "["
expect "◀ 巻き戻し"
tmux send-keys -t "$session" "}" S
expect "◀ 巻き戻し"
tmux send-keys -t "$session" Escape
expect "3/5 稼働中"

# 障害レポート。
tmux send-keys -t "$session" 2 W
expect "書き出しました"
report=$(ls "$dir"/.devdeck/reports/*.html)
! grep -q smoke-secret "$report" || fail "伏せるヘッダーがレポートに残っている"
node "$here/check-report.mjs" "$report" "巻き戻し" "smoke-output"

# AI からの問い合わせ。読むだけで、Webhook の中身は出ない。
ask() {
    printf '%s\n' \
        '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"smoke","version":"1"}}}' \
        '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
        "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/call\",\"params\":{\"name\":\"$1\",\"arguments\":$2}}" |
        (cd "$dir" && "$bin" mcp)
}
ask devdeck_status '{}' | grep -q "web: 稼働中" || fail "MCP で状態を読めない"
ask devdeck_logs '{"process":"step"}' | grep -q "step-done" || fail "MCP でログを読めない"
ask devdeck_events '{}' >"$dir/events"
grep -q "POST /hooks/pay" "$dir/events" || fail "MCP で出来事を読めない"
! grep -q smoke-secret "$dir/events" || fail "MCP の答えに伏せる値が入っている"

# stubborn は SIGTERM を無視するので、強制終了まで進む。
tmux send-keys -t "$session" q q
expect "EXIT=0"
[ ! -e "$dir/.devdeck/devdeck.sock" ] || fail "MCP のソケットが残っている"
ask devdeck_status '{}' | grep -q "動いていません" || fail "止まっているときの MCP の答えがおかしい"
[ "$(left)" = 0 ] || fail "終了した後に子プロセスが残っている"

# ひな形の作成、文字の入力、設定の読み直し。
mkdir "$dir/new"
echo 'echo: stty -echo; echo ask-$((40+2)); read a; stty echo; echo "got-$a"; read b; echo "then-$b"; sleep 7101.5' >"$dir/new/Procfile"
tmux kill-session -t "$session"
tmux -u new-session -d -s "$session" -x 100 -y 24 \
    "cd '$dir/new' && '$bin' init && '$bin'; echo EXIT=\$?; sleep 30"
# 見出しに出るコマンドの文字と取り違えないよう、計算した結果を待つ。
expect "ask-42"
tmux send-keys -t "$session" i
expect "に入力"
tmux send-keys -t "$session" -l "hidden"
expect "••••••"
tmux send-keys -t "$session" Enter
expect "got-hidden"
tmux send-keys -t "$session" -l "日本語"
tmux send-keys -t "$session" Enter Escape
expect "then-日本語"
cp "$dir/new/devdeck.toml" "$dir/new/before.toml"
echo '[[process' >>"$dir/new/devdeck.toml"
expect "設定が変わりました"
tmux send-keys -t "$session" L L
expect "設定を読み直せません"
expect "1/1 稼働中"
{ cat "$dir/new/before.toml"; printf '\n[[process]]\nname = "added"\ncommand = "sleep 7101.5"\n'; } >"$dir/new/devdeck.toml"
tmux send-keys -t "$session" L L
expect "2/2 稼働中"
tmux send-keys -t "$session" q q
expect "EXIT=0"
[ "$(left)" = 0 ] || fail "読み直した後に子プロセスが残っている"

# 窓を閉じたとき（HUP）と、外から終わるよう頼まれたとき（TERM）。どちらも子プロセスを止めてから終わる。
# keep は HUP を無視するので、devdeck が止めなければ残る。
cat >"$dir/hup.toml" <<'TOML'
[[process]]
name = "keep"
command = "trap '' HUP; echo keep-$((40+2)); while :; do sleep 7101.5; done"

[mcp]
TOML
gone() {
    i=0
    while [ -e "$dir/.devdeck/devdeck.sock" ] || [ "$(left)" != 0 ]; do
        i=$((i + 1))
        [ "$i" -lt 150 ] || { echo "失敗: $1、子プロセスかソケットが残っている" >&2; exit 1; }
        sleep 0.1
    done
}
for how in window TERM; do
    tmux new-session -d -s "$session-$how" -x 100 -y 30 "cd '$dir' && exec '$bin' -f hup.toml"
    i=0
    while ! tmux capture-pane -pt "$session-$how" | grep -q keep-42; do
        i=$((i + 1))
        [ "$i" -lt 100 ] || { echo "失敗: $how の確認で devdeck が起動しない" >&2; exit 1; }
        sleep 0.1
    done
    [ "$(left)" != 0 ] || { echo "失敗: $how の確認で子プロセスが見つからない" >&2; exit 1; }
    case $how in
        window) tmux kill-session -t "$session-$how" ;;
        TERM) kill -TERM "$(tmux display-message -pt "$session-$how" '#{pane_pid}')" ;;
    esac
    gone "$how で終わった後"
done
echo "ok: 起動順、画面の表示、停止、再起動、検索、監視、Go のテスト、Webhook、巻き戻し、レポート、MCP、プラグイン、後始末、ひな形、文字の入力、設定の読み直し、窓を閉じたとき"

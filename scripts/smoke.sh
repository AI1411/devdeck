#!/bin/sh
# 本物の端末（tmux）で devdeck を動かし、表示と後始末を確かめる。
# 使い方: scripts/smoke.sh <devdeck の実行ファイル>
set -eu

bin=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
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
TOML

fail() {
    echo "失敗: $1" >&2
    tmux capture-pane -pt "$session" >&2 || true
    exit 1
}

# 画面に $1 が出るまで待つ。
expect() {
    i=0
    while ! tmux capture-pane -pt "$session" | grep -qF -- "$1"; do
        i=$((i + 1))
        [ "$i" -lt 100 ] || fail "「$1」が表示されない"
        sleep 0.1
    done
}

left() { ps -axo stat,args | grep -v '^Z' | grep -c 'sleep 7101\.5$' || true; }

tmux -u new-session -d -s "$session" -x 100 -y 24 \
    "cd '$dir' && '$bin'; echo EXIT=\$?; sleep 30"
expect "2/3 稼働中"
expect "日本語-42"
expect "終了 3"
[ "$(left)" = 2 ] || fail "子プロセスが起動していない"

tmux send-keys -t "$session" s
expect "停止しました"
[ "$(left)" = 0 ] || fail "停止した後に子プロセスが残っている"
tmux send-keys -t "$session" r
expect "2/3 稼働中"

# stubborn は SIGTERM を無視するので、強制終了まで進む。
tmux send-keys -t "$session" q
expect "EXIT=0"
[ "$(left)" = 0 ] || fail "終了した後に子プロセスが残っている"
echo "ok: 画面の表示、停止、再起動、後始末"

#!/bin/sh
# 一時的な PostgreSQL を立て、本物の端末（tmux）で DB のタブを確かめる。
# 使い方: scripts/db-smoke.sh <devdeck の実行ファイル> [PostgreSQL の bin フォルダ]
set -eu

bin=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
pg=${2:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | tail -1)}
[ -x "$pg/initdb" ] || { echo "PostgreSQL が見つかりません" >&2; exit 1; }
port=47125
dir=$(mktemp -d)
session="devdeck-db-$$"
clients=""

# initdb は root では動かない。
as_pg() { if [ "$(id -u)" = 0 ]; then runuser -u postgres -- "$@"; else "$@"; fi; }

cleanup() {
    tmux kill-session -t "$session" 2>/dev/null || true
    for p in $clients; do kill "$p" 2>/dev/null || true; done
    as_pg "$pg/pg_ctl" -D "$dir/data" -m immediate -w stop >/dev/null 2>&1 || true
    rm -rf "$dir"
}
trap cleanup EXIT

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
        [ "$i" -lt 150 ] || fail "「$1」が表示されない"
        sleep 0.1
    done
}

start_pg() {
    as_pg "$pg/pg_ctl" -D "$dir/data" -l "$dir/data/log" -w \
        -o "-p $port -c listen_addresses=127.0.0.1 -c unix_socket_directories=''" start >/dev/null
}

sql() { PGPASSWORD=smoke-secret PGAPPNAME=$1 "$pg/psql" -qX -h 127.0.0.1 -p "$port" -U owner "${2:--q}" postgres; }

printf 'smoke-secret\n' >"$dir/pw"
chmod 755 "$dir"
[ "$(id -u)" != 0 ] || install -d -o postgres -m 700 "$dir/data"
as_pg "$pg/initdb" -D "$dir/data" -U owner --pwfile="$dir/pw" -A scram-sha-256 -E UTF8 --locale=C >/dev/null
start_pg
echo "create table t (x int); insert into t values (0); create role weak login password 'smoke-secret';" | sql setup

# トランザクションを開いたまま何もしない接続と、それを待つ接続と、長いクエリ。
mkfifo "$dir/holder"
sql holder <"$dir/holder" >/dev/null 2>&1 &
clients="$clients $!"
exec 3>"$dir/holder"
echo "begin; update t set x = 1;" >&3
sleep 0.5
echo "update t set x = 2;" | sql waiter >/dev/null 2>&1 &
clients="$clients $!"
echo "select pg_sleep(60) /* 長い処理 */;" | sql sleeper >/dev/null 2>&1 &
clients="$clients $!"

printf '[[process]]\nname = "a"\ncommand = "exec sleep 60"\n\n[db]\nurl_env = "SMOKE_DB"\n' >"$dir/devdeck.toml"

# 利用者 $1 で devdeck を起動し、DB のタブを開く。
open_deck() {
    tmux -u new-session -d -s "$session" -x 130 -y 24 \
        "cd '$dir' && SMOKE_DB='postgres://$1:smoke-secret@localhost:$port/postgres' '$bin'; echo EXIT=\$?; sleep 30"
    expect "4 DB"
    tmux send-keys -t "$session" 4
}

close_deck() {
    ! tmux capture-pane -pt "$session" | grep -q smoke-secret || fail "パスワードが見えている"
    tmux send-keys -t "$session" q q
    expect "EXIT=0"
    tmux kill-session -t "$session"
}

open_deck owner
expect "ロック待ち 1件"
expect "● 原因"
expect "トランザクション中で待機"
expect "└"
expect "pg_sleep"
expect "owner/sleeper"
expect "最後のクエリ"
as_pg "$pg/pg_ctl" -D "$dir/data" -m immediate -w stop >/dev/null
expect "更新停止"
expect "再接続まで"
start_pg
expect "2秒ごとに更新"
expect "ロック待ちはありません"
close_deck

echo "select pg_sleep(60);" | sql sleeper >/dev/null 2>&1 &
clients="$clients $!"
open_deck weak
expect "権限なし"
expect "クエリの内容は見えません"
# 相手が固まっても、画面と終了を待たせない。
frozen=$(echo "select pid from pg_stat_activity where application_name = 'devdeck';" | sql finder -At)
kill -STOP "$frozen"
expect "返事がありません"
kill -CONT "$frozen"
close_deck

# PostgreSQL を devdeck から動かす。監視の接続が残っていると、終了を待ち続けて強制終了になる。
for p in $clients; do kill "$p" 2>/dev/null || true; done
as_pg "$pg/pg_ctl" -D "$dir/data" -m immediate -w stop >/dev/null
run=""
[ "$(id -u)" != 0 ] || run="runuser -u postgres --"
cat >"$dir/devdeck.toml" <<TOML
[[process]]
name = "pg"
command = "exec $run $pg/postgres -D $dir/data -p $port -c listen_addresses=127.0.0.1 -c unix_socket_directories=''"
ready = { port = $port }

[log]
log_dir = "logs"

[db]
url_env = "SMOKE_DB"
TOML
open_deck owner
expect "2秒ごとに更新"
close_deck
grep -q "database system is shut down" "$dir/logs/pg.log" || { cat "$dir/logs/pg.log" >&2; fail "PostgreSQL が正常に終わっていない"; }
! grep -q "強制終了" "$dir/logs/pg.log" || fail "PostgreSQL を強制終了している"
echo "ok: ロック待ちの原因、実行中のクエリ、切断と再接続、権限不足、固まった相手、PostgreSQL の正常な終了"

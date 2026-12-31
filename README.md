# devdeck

開発用のプロセスとログを1画面で扱う端末ツールです。Bloodで書いています。

`devdeck.toml` に普段使うコマンドを書いておくと、まとめて起動し、状態とログを切り替えて見られます。閉じると、起動したプロセスも止まります。

[![ログ、テスト、Webhook、DB、障害レポートを順に見せる、devdeck の画面](docs/media/demo.gif)](docs/media/demo.mp4)

[動作確認の動画を見る（2分40秒、字幕付き、音声なし）](docs/media/demo.mp4)

```text
 devdeck                                          devdeck.toml  3/5 稼働中
 ≡ すべてのログ         0 │ すべてのログ  届いた順
 ● api                12s │ ─────────────────────────────────────────────
 ● web                12s │ 09:12:01 api     INFO listening on :8080
 ✕ migrate      !1 終了 1 │ 09:12:03 web     ready on :3000
 ▲ worker           ↻2 3s │ 09:12:07 worker  ERROR queue: timeout
 ○ mailer            停止 │ 09:12:09 api     INFO GET /users 200
 / 検索  e 前のエラー  ^p 操作を探す  z 折り返し  ? キー操作  q 終了
```

## 使い方

Apple Silicon の macOS 15 以降では、Homebrew で入れられます。

```sh
brew install ai1411/tap/devdeck
devdeck init         # フォルダにあるものから devdeck.toml を作る
devdeck              # ./devdeck.toml を読んで起動する
devdeck -f 別の.toml
```

ソースからビルドする場合は、[Blood 0.0.26](https://github.com/anomalyco/blood/releases/tag/v0.0.26) を入れて `blood build -o devdeck` を実行します。

`devdeck init` は、Procfile、package.json、go.mod、compose のファイル、Cargo.toml、manage.py、bin/rails を、このフォルダとすぐ下のフォルダから探します。すでにある devdeck.toml は変えません。自分で書くときは、次のようにします。

```toml
[[process]]
name = "api"
command = "go run ./cmd/api"

[[process]]
name = "web"
command = "npm run dev"
cwd = "web"                 # 設定ファイルのあるフォルダが基準
env = { PORT = "3000" }
autostart = false           # 自動では起動せず、s で起動する
```

`.env` を使うなら、`env_file = ".env"` か `env_file = [".env", ".env.local"]` と書きます。場所は設定ファイルのあるフォルダが基準です。同じ名前は後のファイルを使い、`env` に書いた値を最も優先します。`${HOME}` のような展開はしません。

`command` は `/bin/sh -c` で動きます。`準備; サーバー` のように続けて書くときは、最後を `準備; exec サーバー` としてください。`exec` がないと、停止時に先に終わるのはシェルで、サーバーが後始末をする時間がなくなることがあります。

設定ファイルに書いたコマンドはそのまま実行されます。信頼できる設定ファイルだけを使ってください。

### 起動の順番と再起動

```toml
[[process]]
name = "db"
command = "docker compose up postgres"
ready = { port = 5432 }                 # 準備完了とみなす条件

[[process]]
name = "api"
command = "go run ./cmd/api"
depends_on = ["db"]                     # db の準備ができてから起動し、停止は逆順
restart = "on-failure"                  # never（既定）, on-failure, always
watch = { paths = ["cmd", "internal"], ignore = ["**/*_test.go"] }
```

止めるときは SIGTERM を送り、5秒たっても残っていれば強制終了します。プロセスごとに変えられます。

```toml
[[process]]
name = "db"
command = "exec postgres -D data"
stop_signal = "INT"                     # TERM（既定）, INT, QUIT, HUP
stop_timeout = 30                       # 強制終了するまでの秒数。1〜300
```

PostgreSQL は、接続が残っていると SIGTERM では終わりません。`INT` なら、接続を切って終わります。

| `ready` の書き方 | 準備完了とみなすとき |
| --- | --- |
| 書かない | 起動したとき |
| `{ port = 5432 }` | 端末内のポートに接続できたとき |
| `{ http = "http://localhost:8080/health" }` | 2xx が返ったとき |
| `{ log = "listening" }` | 出力にこの文字列が出たとき |
| `{ command = "pg_isready" }` | コマンドが0で終わったとき（1回5秒まで） |
| `{ exit = true }` | プロセス自身が0で終わったとき。マイグレーションなどに使う |

ポートが起動する前から使われていると、ログに注意が出ます。その相手の返事で準備完了になることがあるためです。

待つのは60秒までです。`{ port = 5432, timeout = 120 }` のように秒数で変えられます。時間内に準備ができないと、後のプロセスは起動しません。

- `restart` は1秒、2秒、4秒と間隔を延ばして（最大30秒）起動し直します。続けて10回終わったらやめます。60秒以上動けば数え直します。`s` で止めたものは起動しません。続けて落ちたプロセスには、`↻3` のような回数と直前の終了コードが出て、60秒動き続けるまで印が ▲ のままになります。
- `watch.paths` はフォルダで書きます。`.git`、`node_modules`、.gitignore の対象、`ignore` に書いたものは無視します。

### 設定を直したら

動いている間に設定ファイルか `env_file` を保存すると、右上に「設定が変わりました」と出ます。`L` を2回押すと、すべて止めてから、新しい設定で起動し直します。誤りがあれば、動いているものはそのままで、場所を示します。それまでのログと巻き戻しの記録は消えます。

### プロセスに文字を入力する

`i` を押すと、選んだプロセスに文字を送れます。デバッガや、Y/n を聞いてくるコマンドに使います。`Enter` で1行を送り、`Ctrl-c` と `Ctrl-d` も送れます。`Esc` で戻ります。パスワードのように、プロセスが入力を表示しない設定にしている間は、`••••` と伏せて表示します。vim や htop のような、画面全体を使うプログラムには向きません。

### 起動の前に確かめる

```sh
devdeck plan                            # 何も起動せずに、起動から終了までの流れを表示する
devdeck plan --fail api@3               # 3秒後に api が落ちたら（@3 を省くと、起動のたびに落ちる）
devdeck plan --slow db                  # db が準備完了にならなかったら
devdeck check                           # 起こりうる状態をすべて調べる
```

`check` は、準備完了、時間切れ、終了がどの順で起きるかをすべて試し、起動しないままになるプロセスと、そこまでの手順を示します。設定の誤り（同じポートで準備完了を確かめている、書いたフォルダがないなど）があれば、終了コードは1です。どちらも、本番と同じ起動の判断を使います。`check` は、自動の再起動が10回の上限に達しないものとして調べます。

### ログ

`/` で検索し、`n` と `N` で前後の一致へ移ります。`f` で一致した行だけの表示になり、もう一度押すと元の位置に戻ります。すべて小文字で入力すると、大文字と小文字を区別しません。

一覧の先頭の「すべてのログ」（`0`）を選ぶと、全プロセスのログが届いた順に、時刻とプロセス名付きで並びます。検索や絞り込みも、1つのプロセスのログと同じように使えます。新しいほうから5000行までを残します。

`z` で、長い行の折り返しと横送り（`h` / `l`）を切り替えます。

エラーの行には色が付き、`e` で前のエラーの行へ移ります。まだ見ていないエラーの行の数は、一覧に `!3` のように出て、そのログを見ると消えます。見分けるのは、`ERROR`、`panic:`、`"level":"error"` のような決まった書き方だけです。

`w` で、見ているログを `.devdeck/logs/` に保存します。起動中ずっと書き続けるには、次のように書きます。

```toml
[log]
log_dir = ".devdeck/logs"               # 1ファイル10MBまで、3つ残す
```

ログには秘密情報が混ざることがあります。ファイルは本人だけが読める権限で作ります。`.devdeck/` には、中身をすべて Git の対象から外す `.gitignore` を自動で置きます。ほかの場所に書くときは、自分で .gitignore に入れてください。

### コピーする、ブラウザで開く

`y` で、見ているものをコピーします。

| タブ | コピーするもの |
| --- | --- |
| プロセス | 画面に見えているログ。検索やエラーで選んだ行が見えていれば、その行だけ |
| テスト | 選んだテストをもう一度動かすコマンド |
| Webhook | 同じ要求を送る curl のコマンド。伏せた値は `[redacted]` のままなので、必要なら書き換えます |

端末のコピー用の指示（OSC 52）を使うので、SSH の先で動かしていても、手元にコピーされます。Ghostty、kitty、WezTerm などが対応しています。iTerm2 では、設定で「Applications in terminal may access clipboard」を有効にします。tmux の中では、`set -g set-clipboard on` が必要です。macOS 標準のターミナルなど、対応していない端末もあります。使えないときは、`w` でログを保存するか、端末の選択機能を使ってください（多くの端末では、Shift か Option を押しながら選びます）。

`o` で、選んだプロセスをブラウザで開きます。開くのは、設定の `url`、`ready` の `http` の接続先、待ち受けているポートの順で決めます。ポートが複数あるときは、`url` を書いてください。

```toml
[[process]]
name = "web"
command = "npm run dev"
url = "http://localhost:3000/admin"     # http か https だけ
```

### 配色

```toml
[ui]
theme = "auto"                          # dark（既定）, light, auto
```

`auto` は、端末に背景の色を問い合わせて合わせます。答えない端末では、暗い配色になります。障害レポートも、書き出したときの配色になります。

### Go のテスト

```toml
[test]
dir = "backend"                         # go.mod のあるフォルダ。書かなければ設定ファイルのフォルダ
```

`[test]` を書くと「テスト」のタブが出ます。数字キーかクリックで切り替えます。`.go` を保存すると、そのパッケージのテストだけが動きます。実行中にもう一度保存すると、古い実行を止めてやり直します。

- 変更したパッケージを使っている側のテストは、自動では動きません。`a` ですべて実行します。`go.mod` と `go.sum` を変えたときも、すべて実行します。
- 失敗した枝だけが自動で開き、右側に出力と時間が出ます。`Enter` で開閉します。
- `r` で、失敗したテストだけをもう一度動かします。サブテストの失敗は、親のテストごと動かします。

`F` は、選んだテスト（パッケージを選べば、そのすべて）を最大200回、4つ同時に動かし、ときどき失敗しないかを確かめます。最初の失敗で止まり、何回目に失敗したか、再現するためのコマンド、出力を表示します。もう一度 `F` を押すか、`.go` を保存するとやめます。テストは同時に動くので、同じポートやファイルを取り合うテストは、それだけで失敗することがあります。

### Webhook

```toml
[webhook]
port = 4010
forward = "http://127.0.0.1:8080"       # 再送先。この端末のアドレスだけ
auto_forward = false                    # true なら、届いたときにも送る
reset = "make db-reset"                 # 任意。壊れる並びを探すとき、毎回の始めに動かす
check = "./scripts/check-ledger.sh"     # 任意。送り終えた後に動かし、0以外なら壊れたとみなす
```

`http://127.0.0.1:4010` に届いた要求を、どのパスとメソッドでも受け取って200を返し、`.devdeck/webhooks/` に保存します。アプリが止まっていても受け取れます。新しい500件まで残し、本文は1MiBまでです。「Webhook」のタブ（`3`）で内容を見て、`r` でアプリへ送り直します。

- Authorization、Cookie と、名前に signature、token、secret、api-key を含むヘッダーは伏せて表示します。`v` で切り替えます。保存するファイルには元の値が入ります。
- 再送では、元のメソッド、パス、ヘッダー、本文を使います。Host、Content-Length など、接続ごとに決まるヘッダーだけを作り直します。
- 署名に時刻が含まれるサービスでは、古い内容の再送をアプリが拒否することがあります。
- 受け付けるのはこの端末からの接続だけです。外部サービスから受け取るには、`cloudflared tunnel --url http://127.0.0.1:4010` などのトンネルを `[[process]]` に書いて一緒に動かします。

#### 壊れる並びを探す

重複や順番の入れ替わりで壊れるかを、`B` で調べられます。選んだ Webhook とその前に届いた分（合わせて6件まで）を、重複、入れ替え、同時、間を空けるなど、並びを変えてアプリへ送ります。5xx が返るか、返事がないか、`check` が失敗すると壊れたとみなし、まだ壊れる範囲で並びを短くしていきます。

```text
2 件の並びで壊れました
理由: 500 が返りました

1. POST /hooks/refund
2. POST /hooks/order  （前の返事の後）

最後に 3 回送り直し、3 回壊れました。
```

- 送るのは最大200通り、5分までです。`B` でやめられます。
- アプリは本物の Webhook として処理します。アプリの先で外部のサービスを呼ぶなら、テスト用の設定にしてから使ってください。
- `reset` がないと、前の回で変わった状態が次の回に残ります。短くした並びだけでは再現しないことがあるので、最後の「何回壊れたか」を確かめてください。

### DB

```toml
[db]
url_env = "DATABASE_URL"                # PostgreSQL のURLを入れた環境変数の名前
```

「DB」のタブ（`4`）に、接続先のDBで実行中のクエリを経過時間の長い順に出し、2秒ごとに更新します。ロック待ちがあれば、待たせている接続を「● 原因」として上に、待っている接続をその下に並べます。クエリを終えたのにトランザクションを開いたままの接続も、原因として出ます。

- 接続できるのは、この端末の PostgreSQL（localhost、127.0.0.1）だけです。TLS と MD5 認証には対応していません。
- URL は設定ファイルに直接書けません。環境変数は、devdeck を起動するシェルで設定します。
- 読むだけです。クエリの中止や接続の切断はできません。
- ほかの利用者のクエリが「権限なし」になるときは、`grant pg_read_all_stats to 利用者;` で見えるようになります。

### CPU、メモリ、ポート

一覧の2行目に、子プロセスまで合計した値が出ます。取得できない値は `-` です。CPU は `ps` の値で、今この瞬間の値ではありません（Linux では起動してからの平均、macOS では直近の平均）。ポートの表示には `lsof` が必要です。

### プラグイン（Lua）

```toml
[[plugin]]
file = "devdeck/errors.lua"             # 設定ファイルのフォルダから見た場所。書いた順に通す
```

プロセスのログを書き換え、「集計」のタブ（`5`）に好きな行を出せます。

```lua
local errors = {}

-- 1行ごとに呼ばれる。文字列を返すと書き換え、false を返すと隠し、何も返さなければそのまま出す。
function on_line(process, line)
  if line:find("GET /healthz", 1, true) then return false end
  if line:find("ERROR", 1, true) then errors[process] = (errors[process] or 0) + 1 end
  return (line:gsub("token=%w+", "token=***"))
end

-- 「集計」のタブに出す行を返す。
function view()
  local out = {}
  for process, n in pairs(errors) do out[#out + 1] = process .. " のエラー " .. n end
  table.sort(out)
  return out
end
```

- 書き換えた結果は、巻き戻し、障害レポート、MCP にも使われます。`log_dir` のファイルには元のログを書きます。準備完了の `log` も元のログで判定します。
- `on_line` に渡す `line` からは色の指定を除きます。書き換えなかった行の色は残ります。
- Lua からファイル、通信、プロセス、環境変数は使えません。`io` や `os` もありません。
- 1回に使える処理の量とメモリには上限があります。超えるかエラーになると、そのプラグインだけを止め、理由を「集計」のタブに出します。ログはそのまま流れます。
- `on_line` があると、行は改行が届いてから表示されます。改行のない入力待ちの表示などは、プロセスが終わるまで出ません。
- 直したファイルは、devdeck を起動し直すと読み込まれます。

### AI から読む（MCP）

```toml
[mcp]
```

と書いて devdeck を起動しておくと、`devdeck mcp` を通じて、AI がプロセスの状態、ログ、失敗したテスト、直近の出来事を読めます。Claude Code なら次のように登録します。

```sh
claude mcp add devdeck -- devdeck mcp -f /path/to/devdeck.toml
```

- 読むだけです。起動、停止、Webhook の送信など、何かを変える道具はありません。
- つながるのは、同じ端末の同じ利用者だけです。通信のポートは開きません。
- Webhook の本文、ヘッダー、URL の `?` から後ろと、SQL は渡しません。
- **ログとテストの出力はそのまま渡ります。** 秘密の値を出力するプロセスがあるときは、使わないでください。

### 巻き戻して見る

アプリが落ちたら `b` を押します。最後に起きた失敗の時点の画面に戻り、そのときのログ、テスト、Webhook、DB の様子をそのまま見られます。

| キー | 動き |
| --- | --- |
| `←` `→` | 1秒分ずつ動く（出力のない間は飛ばす） |
| `[` `]` | 前後の出来事（起動、終了、テストの失敗、Webhook の受信など）へ動く |
| `{` `}` | 記録の最初、最後へ動く |
| `Esc`、`b`、`q` | 今の画面に戻る |

見ている間もプロセスは動き続け、届いた出力は失われません。起動や停止などの操作は、今の画面に戻るまで使えません。記録はメモリに約16MBまで残し、超えたら古いものから捨てます。

### 障害レポート

`W` で、残っている記録を1つの HTML ファイルにして `.devdeck/reports/` に書き出します。巻き戻している間に押すと、その時点から始まるレポートになります。

ブラウザで開くと、devdeck と同じ画面を時刻のつまみやキーで行き来できます。受け取る人に devdeck は要りません。ファイルの中だけで動き、通信はしません。

**渡す前に確かめてください。** ログ、起動コマンド、SQL、Webhook の本文と URL がそのまま入ります。Webhook の `Authorization` や `Cookie` などのヘッダーの値と、設定した環境変数の値は入りません。

### キー操作

`?` で一覧が出ます。`Ctrl-p` では、操作名とプロセス名で操作を探せます。`q` を2回押すと、すべて止めて終わります。動いているものがなければ、1回で終わります。止まるのを待っている間にもう一度押すと、待たずに強制終了します。`X`（すべて停止）も、2回押すと止まります。

## 設計と実装タスク

[要件定義](docs/requirements.md) · [詳細設計](docs/design.md) · [Issue 一覧](https://github.com/AI1411/devdeck/issues)

P0 は初版、P1 は毎日使うための機能、P2〜P4 はテスト、Webhook、DB、P5 は記録と調査、P6 は画面と操作の改善、P7 は仕上げです。

<a name="tasks"></a>

### P0　第1段階 プロセスとログ

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R01](docs/requirements.md#r01) | [#1 設定ファイルを読み、誤りの場所を示す](https://github.com/AI1411/devdeck/issues/1) | なし |
| [R02](docs/requirements.md#r02) | [#2 プロセスを起動し、出力をすべて受け取る](https://github.com/AI1411/devdeck/issues/2) | R01 |
| [R03](docs/requirements.md#r03) | [#3 停止と再起動で子孫プロセスを残さない](https://github.com/AI1411/devdeck/issues/3) | R02 |
| [R04](docs/requirements.md#r04) | [#4 ログを色付きの行として保持する](https://github.com/AI1411/devdeck/issues/4) | R02 |
| [R05](docs/requirements.md#r05) | [#5 一覧とログを1画面で切り替える](https://github.com/AI1411/devdeck/issues/5) | R03、R04 |
| [R06](docs/requirements.md#r06) | [#6 一括操作と安全な終了](https://github.com/AI1411/devdeck/issues/6) | R05 |
| [R07](docs/requirements.md#r07) | [#7 macOSで確かめ、Homebrewで配布する](https://github.com/AI1411/devdeck/issues/7) | R06 |

### P1　第2段階 毎日使うための機能

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R08](docs/requirements.md#r08) | [#8 依存関係の順に起動し、準備完了を待つ](https://github.com/AI1411/devdeck/issues/8) | R03 |
| [R09](docs/requirements.md#r09) | [#9 異常終了したら自動で再起動する](https://github.com/AI1411/devdeck/issues/9) | R03 |
| [R10](docs/requirements.md#r10) | [#10 ファイルの変更で再起動する](https://github.com/AI1411/devdeck/issues/10) | R03 |
| [R11](docs/requirements.md#r11) | [#11 ログを検索し、一致した行に絞り込む](https://github.com/AI1411/devdeck/issues/11) | R05 |
| [R12](docs/requirements.md#r12) | [#12 ログをファイルに保存する](https://github.com/AI1411/devdeck/issues/12) | R04 |
| [R13](docs/requirements.md#r13) | [#13 CPU、メモリ、ポートを表示する](https://github.com/AI1411/devdeck/issues/13) | R05 |
| [R14](docs/requirements.md#r14) | [#14 コマンドパレットから操作する](https://github.com/AI1411/devdeck/issues/14) | R05 |

### P2　第3段階 テスト

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R15](docs/requirements.md#r15) | [#15 画面をタブで分ける](https://github.com/AI1411/devdeck/issues/15) | R05 |
| [R16](docs/requirements.md#r16) | [#16 保存のたびにGoのテストを実行する](https://github.com/AI1411/devdeck/issues/16) | R10、R15 |
| [R17](docs/requirements.md#r17) | [#17 テスト結果をツリーで見る](https://github.com/AI1411/devdeck/issues/17) | R16 |
| [R18](docs/requirements.md#r18) | [#18 失敗したテストだけを再実行する](https://github.com/AI1411/devdeck/issues/18) | R17 |

### P3　第4段階 Webhook

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R19](docs/requirements.md#r19) | [#19 Webhookを受信して保存する](https://github.com/AI1411/devdeck/issues/19) | R15 |
| [R20](docs/requirements.md#r20) | [#20 受信した内容を確かめる](https://github.com/AI1411/devdeck/issues/20) | R19 |
| [R21](docs/requirements.md#r21) | [#21 受信した内容をアプリへ再送する](https://github.com/AI1411/devdeck/issues/21) | R20 |

### P4　第5段階 DB監視

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R22](docs/requirements.md#r22) | [#22 PostgreSQLの実行中クエリを見る](https://github.com/AI1411/devdeck/issues/22) | R15 |
| [R23](docs/requirements.md#r23) | [#23 ロック待ちの原因になっている接続を示す](https://github.com/AI1411/devdeck/issues/23) | R22 |

### P5　第6段階 記録と調査

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R24](docs/requirements.md#r24) | [#32 障害の瞬間まで巻き戻す](https://github.com/AI1411/devdeck/issues/32) | R05、R17、R20 |
| [R25](docs/requirements.md#r25) | [#33 ブラウザで開ける障害レポートを書き出す](https://github.com/AI1411/devdeck/issues/33) | R24 |
| [R26](docs/requirements.md#r26) | [#34 アプリが壊れる Webhook の最小の並びを探す](https://github.com/AI1411/devdeck/issues/34) | R21 |
| [R27](docs/requirements.md#r27) | [#35 起動の設定を、起こりうる状態すべてで確かめる](https://github.com/AI1411/devdeck/issues/35) | R08、R09 |
| [R28](docs/requirements.md#r28) | [#36 何も起動せずに、起動の流れを確かめる](https://github.com/AI1411/devdeck/issues/36) | R08、R09 |
| [R29](docs/requirements.md#r29) | [#37 Lua でログの整形と集計を足す](https://github.com/AI1411/devdeck/issues/37) | R05、R15 |
| [R30](docs/requirements.md#r30) | [#38 AI からログとテスト結果を読めるようにする](https://github.com/AI1411/devdeck/issues/38) | R15、R24 |
| [R31](docs/requirements.md#r31) | [#39 ときどき失敗するテストを見つける](https://github.com/AI1411/devdeck/issues/39) | R17、R18 |

### P6　第7段階 画面と操作の改善

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R32](docs/requirements.md#r32) | [#51 終了と全停止の押し間違いを防ぐ](https://github.com/AI1411/devdeck/issues/51) | R06 |
| [R33](docs/requirements.md#r33) | [#52 長いログを折り返して読む](https://github.com/AI1411/devdeck/issues/52) | R05、R11 |
| [R34](docs/requirements.md#r34) | [#53 落ち続けるプロセスを見分ける](https://github.com/AI1411/devdeck/issues/53) | R09 |
| [R35](docs/requirements.md#r35) | [#54 画面の下の操作案内を充実させる](https://github.com/AI1411/devdeck/issues/54) | R14 |
| [R36](docs/requirements.md#r36) | [#55 全プロセスのログをまとめて見る](https://github.com/AI1411/devdeck/issues/55) | R04、R05、R11 |
| [R37](docs/requirements.md#r37) | [#56 エラーの行へ移動する](https://github.com/AI1411/devdeck/issues/56) | R05、R11 |
| [R38](docs/requirements.md#r38) | [#57 ログ、再現コマンド、Webhook をコピーする](https://github.com/AI1411/devdeck/issues/57) | R05、R17、R20 |
| [R39](docs/requirements.md#r39) | [#58 プロセスの URL をブラウザで開く](https://github.com/AI1411/devdeck/issues/58) | R08、R13 |
| [R40](docs/requirements.md#r40) | [#59 コマンドパレットで今のタブの操作を先に出す](https://github.com/AI1411/devdeck/issues/59) | R14 |
| [R41](docs/requirements.md#r41) | [#60 明るい配色を選べるようにする](https://github.com/AI1411/devdeck/issues/60) | R05 |

### P7　第8段階 仕上げ

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R42](docs/requirements.md#r42) | [#66 強制終了が届かなかった子プロセスを残さない](https://github.com/AI1411/devdeck/issues/66) | R03 |
| [R43](docs/requirements.md#r43) | [#67 使われているポートを、自分の準備完了とみなさない](https://github.com/AI1411/devdeck/issues/67) | R08 |
| [R44](docs/requirements.md#r44) | [#68 設定ファイルのひな形を作る](https://github.com/AI1411/devdeck/issues/68) | R01 |
| [R45](docs/requirements.md#r45) | [#69 プロセスごとに停止の方法を選ぶ](https://github.com/AI1411/devdeck/issues/69) | R03 |
| [R46](docs/requirements.md#r46) | [#70 .env のファイルを読む](https://github.com/AI1411/devdeck/issues/70) | R01 |
| [R47](docs/requirements.md#r47) | [#71 設定を読み直す](https://github.com/AI1411/devdeck/issues/71) | R05 |
| [R48](docs/requirements.md#r48) | [#72 プロセスに文字を入力する](https://github.com/AI1411/devdeck/issues/72) | R05 |
| [R49](docs/requirements.md#r49) | [#73 設定の誤りを、起動する前に見つける](https://github.com/AI1411/devdeck/issues/73) | R27 |
| [R50](docs/requirements.md#r50) | [#74 保存したデータを Git に入れない](https://github.com/AI1411/devdeck/issues/74) | R19 |
| [R51](docs/requirements.md#r51) | [#75 初めての人に伝わる文書にする](https://github.com/AI1411/devdeck/issues/75) | R07 |

## ライセンス

[MIT](LICENSE)

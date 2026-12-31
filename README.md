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

## できること

- **まとめて起動する。** 依存関係の順に、準備ができるのを待って起動します。落ちたら起動し直し、ファイルを保存したら再起動します。
- **ログを読む。** 全プロセスのログを1つに並べ、検索と絞り込み、エラーの行への移動ができます。
- **調べる。** Go のテスト、届いた Webhook、PostgreSQL のロック待ちを同じ画面で見られます。
- **巻き戻す。** 落ちた瞬間の画面に `b` で戻れます。その記録を、ブラウザだけで再生できる1つの HTML にして渡せます。
- **後に残さない。** 終わるときは、子プロセスの、そのまた子プロセスまで止めます。
- **手を加える。** Lua でログを整えたり、AI から MCP で読んだりできます。

動くのは Apple Silicon の macOS 15 以降と、x86-64 の Linux です。Windows では動きません。

## 始める

```sh
brew install ai1411/tap/devdeck      # Apple Silicon の macOS
```

Linux では、[Blood 0.0.26](https://github.com/anomalyco/blood/releases/tag/v0.0.26) を入れ、このリポジトリで `blood build -o devdeck` を実行します。

```sh
cd 開発しているフォルダ
devdeck init         # フォルダにあるものから devdeck.toml を作る
devdeck              # 起動する
```

`devdeck init` は、Procfile、package.json、go.mod、compose のファイル、Cargo.toml、manage.py、bin/rails を、このフォルダとすぐ下のフォルダから探します。すでにある devdeck.toml は変えません。

自分で書くときは、いつものコマンドを並べます。

```toml
[[process]]
name = "db"
command = "docker compose up postgres"
ready = { port = 5432 }                 # つながるまで、api を待たせる

[[process]]
name = "api"
command = "go run ./cmd/api"
depends_on = ["db"]
watch = { paths = ["cmd", "internal"] } # 保存したら再起動する
```

設定ファイルに書いたコマンドはそのまま実行されます。信頼できる設定ファイルだけを使ってください。

## 最初に覚えるキー

| キー | 動き |
| --- | --- |
| `j` `k` | プロセスを選ぶ |
| `s`、`r` | 起動か停止、再起動 |
| `0` | すべてのログをまとめて見る |
| `/`、`e` | 検索、前のエラーの行 |
| `i` | 選んだプロセスに文字を入力する |
| `b` | 落ちた時点まで巻き戻す |
| `Ctrl-p`、`?` | 操作を探す、キー操作の一覧 |
| `q` を2回 | すべて止めて終わる |

## もっと使う

| したいこと | 説明 |
| --- | --- |
| 設定の書き方を調べる | [設定ファイル](docs/guide.md#設定ファイル)、[起動の順番と再起動](docs/guide.md#起動の順番と再起動)、[設定を直したら](docs/guide.md#設定を直したら) |
| 起動の設定が正しいか確かめる | [`devdeck check` と `devdeck plan`](docs/guide.md#起動の前に確かめる) |
| ログを探す、残す、コピーする | [ログ](docs/guide.md#ログ)、[コピーする、ブラウザで開く](docs/guide.md#コピーするブラウザで開く) |
| 保存のたびにテストを動かす | [Go のテスト](docs/guide.md#go-のテスト) |
| Webhook を受けて、送り直す | [Webhook](docs/guide.md#webhook) |
| DB が詰まった原因を見る | [DB](docs/guide.md#db) |
| 落ちた時点を調べて、人に渡す | [巻き戻して見る](docs/guide.md#巻き戻して見る)、[障害レポート](docs/guide.md#障害レポート) |
| ログを整える、AI に読ませる | [プラグイン](docs/guide.md#プラグインlua)、[MCP](docs/guide.md#ai-から読むmcp) |
| キーを全部見る | [キー操作](docs/guide.md#キー操作) |

## 困ったとき

**停止すると、後始末をせずに終わる**<br>
`準備; サーバー` のように書くと、先に終わるのはシェルです。最後を `準備; exec サーバー` にしてください。5秒で足りなければ `stop_timeout` を延ばします。

**PostgreSQL が強制終了になる**<br>
接続が残っていると SIGTERM では終わりません。`stop_signal = "INT"` を書いてください。

**「ポート N は、起動する前から使われています」と出る**<br>
ほかのプログラムが同じポートを使っています。`lsof -i :N` で調べられます。

**前の devdeck が強制終了され、プロセスが残った**<br>
devdeck 自身が `kill -9` で終わると、子プロセスを止められません。残ったものは `lsof -i :N` や `ps` で探して止めてください。`q`、窓を閉じる、`kill` では残りません。

**コピーできない**<br>
端末が OSC 52 に対応している必要があります。[対応する端末と設定](docs/guide.md#コピーするブラウザで開く)を見てください。

**ログの文字が出てこない**<br>
端末につながっていないと出力をためるプログラムはありますが、devdeck は端末として動かすので、多くはそのまま出ます。`on_line` のあるプラグインを使っていると、改行が届くまで出ません。

ほかの不具合は、[Issue](https://github.com/AI1411/devdeck/issues) に `devdeck --version` と設定を添えて知らせてください。秘密の値は消してください。

## 開発

[要件定義](docs/requirements.md) · [詳細設計](docs/design.md) · [要件とタスクの対応](docs/tasks.md) · [変更履歴](CHANGELOG.md)

```sh
blood check && blood lint && blood test
blood build -o devdeck && scripts/smoke.sh ./devdeck   # tmux、Go、Node.js、python3 が必要
scripts/build-player.sh                                 # 画面のコードを変えたら。wasm-ld が必要
```

## ライセンス

[MIT](LICENSE)

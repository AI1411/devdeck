# 要件とタスクの対応

[README](../README.md) · [要件定義](requirements.md) · [詳細設計](design.md) · [Issue 一覧](https://github.com/AI1411/devdeck/issues)

P0 は初版、P1 は毎日使うための機能、P2〜P4 はテスト、Webhook、DB、P5 は記録と調査、P6 は画面と操作の改善、P7 は仕上げです。

## P0　第1段階 プロセスとログ

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R01](requirements.md#r01) | [#1 設定ファイルを読み、誤りの場所を示す](https://github.com/AI1411/devdeck/issues/1) | なし |
| [R02](requirements.md#r02) | [#2 プロセスを起動し、出力をすべて受け取る](https://github.com/AI1411/devdeck/issues/2) | R01 |
| [R03](requirements.md#r03) | [#3 停止と再起動で子孫プロセスを残さない](https://github.com/AI1411/devdeck/issues/3) | R02 |
| [R04](requirements.md#r04) | [#4 ログを色付きの行として保持する](https://github.com/AI1411/devdeck/issues/4) | R02 |
| [R05](requirements.md#r05) | [#5 一覧とログを1画面で切り替える](https://github.com/AI1411/devdeck/issues/5) | R03、R04 |
| [R06](requirements.md#r06) | [#6 一括操作と安全な終了](https://github.com/AI1411/devdeck/issues/6) | R05 |
| [R07](requirements.md#r07) | [#7 macOSで確かめ、Homebrewで配布する](https://github.com/AI1411/devdeck/issues/7) | R06 |

## P1　第2段階 毎日使うための機能

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R08](requirements.md#r08) | [#8 依存関係の順に起動し、準備完了を待つ](https://github.com/AI1411/devdeck/issues/8) | R03 |
| [R09](requirements.md#r09) | [#9 異常終了したら自動で再起動する](https://github.com/AI1411/devdeck/issues/9) | R03 |
| [R10](requirements.md#r10) | [#10 ファイルの変更で再起動する](https://github.com/AI1411/devdeck/issues/10) | R03 |
| [R11](requirements.md#r11) | [#11 ログを検索し、一致した行に絞り込む](https://github.com/AI1411/devdeck/issues/11) | R05 |
| [R12](requirements.md#r12) | [#12 ログをファイルに保存する](https://github.com/AI1411/devdeck/issues/12) | R04 |
| [R13](requirements.md#r13) | [#13 CPU、メモリ、ポートを表示する](https://github.com/AI1411/devdeck/issues/13) | R05 |
| [R14](requirements.md#r14) | [#14 コマンドパレットから操作する](https://github.com/AI1411/devdeck/issues/14) | R05 |

## P2　第3段階 テスト

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R15](requirements.md#r15) | [#15 画面をタブで分ける](https://github.com/AI1411/devdeck/issues/15) | R05 |
| [R16](requirements.md#r16) | [#16 保存のたびにGoのテストを実行する](https://github.com/AI1411/devdeck/issues/16) | R10、R15 |
| [R17](requirements.md#r17) | [#17 テスト結果をツリーで見る](https://github.com/AI1411/devdeck/issues/17) | R16 |
| [R18](requirements.md#r18) | [#18 失敗したテストだけを再実行する](https://github.com/AI1411/devdeck/issues/18) | R17 |

## P3　第4段階 Webhook

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R19](requirements.md#r19) | [#19 Webhookを受信して保存する](https://github.com/AI1411/devdeck/issues/19) | R15 |
| [R20](requirements.md#r20) | [#20 受信した内容を確かめる](https://github.com/AI1411/devdeck/issues/20) | R19 |
| [R21](requirements.md#r21) | [#21 受信した内容をアプリへ再送する](https://github.com/AI1411/devdeck/issues/21) | R20 |

## P4　第5段階 DB監視

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R22](requirements.md#r22) | [#22 PostgreSQLの実行中クエリを見る](https://github.com/AI1411/devdeck/issues/22) | R15 |
| [R23](requirements.md#r23) | [#23 ロック待ちの原因になっている接続を示す](https://github.com/AI1411/devdeck/issues/23) | R22 |

## P5　第6段階 記録と調査

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R24](requirements.md#r24) | [#32 障害の瞬間まで巻き戻す](https://github.com/AI1411/devdeck/issues/32) | R05、R17、R20 |
| [R25](requirements.md#r25) | [#33 ブラウザで開ける障害レポートを書き出す](https://github.com/AI1411/devdeck/issues/33) | R24 |
| [R26](requirements.md#r26) | [#34 アプリが壊れる Webhook の最小の並びを探す](https://github.com/AI1411/devdeck/issues/34) | R21 |
| [R27](requirements.md#r27) | [#35 起動の設定を、起こりうる状態すべてで確かめる](https://github.com/AI1411/devdeck/issues/35) | R08、R09 |
| [R28](requirements.md#r28) | [#36 何も起動せずに、起動の流れを確かめる](https://github.com/AI1411/devdeck/issues/36) | R08、R09 |
| [R29](requirements.md#r29) | [#37 Lua でログの整形と集計を足す](https://github.com/AI1411/devdeck/issues/37) | R05、R15 |
| [R30](requirements.md#r30) | [#38 AI からログとテスト結果を読めるようにする](https://github.com/AI1411/devdeck/issues/38) | R15、R24 |
| [R31](requirements.md#r31) | [#39 ときどき失敗するテストを見つける](https://github.com/AI1411/devdeck/issues/39) | R17、R18 |

## P6　第7段階 画面と操作の改善

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R32](requirements.md#r32) | [#51 終了と全停止の押し間違いを防ぐ](https://github.com/AI1411/devdeck/issues/51) | R06 |
| [R33](requirements.md#r33) | [#52 長いログを折り返して読む](https://github.com/AI1411/devdeck/issues/52) | R05、R11 |
| [R34](requirements.md#r34) | [#53 落ち続けるプロセスを見分ける](https://github.com/AI1411/devdeck/issues/53) | R09 |
| [R35](requirements.md#r35) | [#54 画面の下の操作案内を充実させる](https://github.com/AI1411/devdeck/issues/54) | R14 |
| [R36](requirements.md#r36) | [#55 全プロセスのログをまとめて見る](https://github.com/AI1411/devdeck/issues/55) | R04、R05、R11 |
| [R37](requirements.md#r37) | [#56 エラーの行へ移動する](https://github.com/AI1411/devdeck/issues/56) | R05、R11 |
| [R38](requirements.md#r38) | [#57 ログ、再現コマンド、Webhook をコピーする](https://github.com/AI1411/devdeck/issues/57) | R05、R17、R20 |
| [R39](requirements.md#r39) | [#58 プロセスの URL をブラウザで開く](https://github.com/AI1411/devdeck/issues/58) | R08、R13 |
| [R40](requirements.md#r40) | [#59 コマンドパレットで今のタブの操作を先に出す](https://github.com/AI1411/devdeck/issues/59) | R14 |
| [R41](requirements.md#r41) | [#60 明るい配色を選べるようにする](https://github.com/AI1411/devdeck/issues/60) | R05 |

## P7　第8段階 仕上げ

| 要件 | タスク | 先行要件 |
| --- | --- | --- |
| [R42](requirements.md#r42) | [#66 強制終了が届かなかった子プロセスを残さない](https://github.com/AI1411/devdeck/issues/66) | R03 |
| [R43](requirements.md#r43) | [#67 使われているポートを、自分の準備完了とみなさない](https://github.com/AI1411/devdeck/issues/67) | R08 |
| [R44](requirements.md#r44) | [#68 設定ファイルのひな形を作る](https://github.com/AI1411/devdeck/issues/68) | R01 |
| [R45](requirements.md#r45) | [#69 プロセスごとに停止の方法を選ぶ](https://github.com/AI1411/devdeck/issues/69) | R03 |
| [R46](requirements.md#r46) | [#70 .env のファイルを読む](https://github.com/AI1411/devdeck/issues/70) | R01 |
| [R47](requirements.md#r47) | [#71 設定を読み直す](https://github.com/AI1411/devdeck/issues/71) | R05 |
| [R48](requirements.md#r48) | [#72 プロセスに文字を入力する](https://github.com/AI1411/devdeck/issues/72) | R05 |
| [R49](requirements.md#r49) | [#73 設定の誤りを、起動する前に見つける](https://github.com/AI1411/devdeck/issues/73) | R27 |
| [R50](requirements.md#r50) | [#74 保存したデータを Git に入れない](https://github.com/AI1411/devdeck/issues/74) | R19 |
| [R51](requirements.md#r51) | [#75 初めての人に伝わる文書にする](https://github.com/AI1411/devdeck/issues/75) | R07 |

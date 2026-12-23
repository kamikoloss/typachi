# typachi

LLM に成り代わったスパイとして、ユーザーの質問に日本語と英語で答えるタイピングゲームのプロトタイプです。Godot 4.8 で開き、F5 で実行します。

## 遊び方

- 表示されたローマ字または英文を打ちます。英字の大文字と小文字は区別しません。
- 日本語は `shi` / `si`、`sha` / `sya`、`nn` / `n` などの打ち分けを受け付け、お手本も打ち方に合わせて変わります。日本語入力 (IME) はオフにしてください。
- 打ち間違いと時間切れで疑惑度が上がり、100% でゲームオーバーです。1 プレイは 9 問です。
- Esc でタイトルに戻ります。

## 構成

| ファイル | 役割 |
| --- | --- |
| `data/prompts.json` | 質問と回答。`reading` に打つ文字(ひらがな、英数字、記号)を書く。`level` は 1〜3。同梱フォントに全角の「！」「？」がないため、半角の `!` `?` を使う |
| `scripts/game_session.gd` | ルールと状態。制限時間、疑惑度、得点の調整値は先頭の定数 |
| `scripts/typing_matcher.gd` | 1 文の入力判定 |
| `scripts/romaji_table.gd` | かなとローマ字の対応表 |
| `scripts/game_screen.gd` | プレイ画面 |
| `scripts/main.gd` | 画面の切り替えと結果表示 |

`GameSession` は `key_accepted` や `answer_completed` などのシグナルを出すので、パチンコ要素はこれにつなぐ想定です。

## テスト

```
godot --headless --path . --import
godot --headless --path . -s tests/run_tests.gd
```

## ライセンス

フォントは M PLUS 1 Code (SIL Open Font License 1.1、`fonts/OFL.txt`) です。

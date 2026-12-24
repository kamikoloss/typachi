# typachi

LLM に成り代わったスパイとして、ユーザーの質問に日本語と英語で答えるタイピングゲームのプロトタイプです。画面の左で仕事 (タイピング) をしながら、右で妄想のパチンコを打ちます。Godot 4.8 で開き、F5 で実行します。

## 遊び方

- 表示されたローマ字または英文を打ちます。英字の大文字と小文字は区別しません。
- 日本語は `shi` / `si`、`sha` / `sya`、`nn` / `n` などの打ち分けを受け付け、お手本も打ち方に合わせて変わります。日本語入力 (IME) はオフにしてください。
- 打ち間違いと時間切れで疑惑度が上がり、100% でゲームオーバーです。
- 9 問で 1 フェーズです。終わると次のフェーズに進み、制限時間が短くなります。疑惑度、得点、コンボ、パチンコ台の状態は引き継ぎます。同じ質問は、全部の質問を出し切るまで出ません。
- 正しく 1 文字打つたびに、パチンコの玉が 1 つ飛びます。ヘソに入ると抽選が始まります。
- Esc でタイトルに戻ります。進み具合は保存しません。タイトルに戻る、ゲームを閉じる、ゲームオーバーのあとに始め直す、のどれでも、パチンコも含めて最初からになります。

## 構成

| ファイル | 役割 |
| --- | --- |
| `data/prompts.json` | 質問と回答 (約 1000 組)。`reading` に打つ文字(ひらがな、英数字、記号)を書く。`level` は 1〜3 で、数字が大きいほど長い。同梱フォントに全角の「！」「？」がないため、半角の `!` `?` を使う |
| `scripts/game_session.gd` | ルールと状態。制限時間、フェーズごとの短縮、疑惑度、得点の調整値は先頭の定数 |
| `scripts/prompt_deck.gd` | 質問をフェーズごとに重複なく配る |
| `scripts/typing_matcher.gd` | 1 文の入力判定 |
| `scripts/romaji_table.gd` | かなとローマ字の対応表 |
| `scripts/game_screen.gd` | プレイ画面 |
| `scripts/pachinko_machine.gd` | パチンコの抽選と進行。確率、継続率、ラウンド数、賞球などは先頭の定数 |
| `scripts/pachinko_layout.gd` | 盤面の寸法と釘の配置 |
| `scripts/pachinko_board.gd` | 玉の物理、入賞の検出、盤面の描画 |
| `scripts/pachinko_display.gd` | 液晶の描画 |
| `scripts/foretell_glow.gd` | 先バレで画面のふちを光らせる |
| `scripts/pachinko.gd` | 盤面と抽選の接続、データ表示 |
| `scripts/main.gd` | 画面の切り替えと結果表示 |

## パチンコの仕様

入賞口の効果、確率、天井と V ストック、先バレなどは [docs/SPEC.md](docs/SPEC.md) にまとめています。

## テスト

```
godot --headless --path . --import
godot --headless --path . -s tests/run_tests.gd
```

## ライセンス

フォントは M PLUS 1 Code (SIL Open Font License 1.1、`fonts/OFL.txt`) です。

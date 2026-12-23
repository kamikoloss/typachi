extends RefCounted
## data/prompts.json から質問を読み込み、1プレイ分を選ぶ。

const PATH := "res://data/prompts.json"
const LEVELS := 3


static func load_all() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(PATH))


## 易しい順に count 問を選ぶ。languages が複数なら各レベルで交互に混ぜる。
static func pick(all: Array, languages: Array, count: int) -> Array:
	var result := []
	for level in range(1, LEVELS + 1):
		var quota := count / LEVELS + (1 if level > LEVELS - count % LEVELS else 0)
		var pools := languages.map(
			func(language: String) -> Array:
				var pool := all.filter(
					func(prompt: Dictionary) -> bool:
						return prompt["language"] == language and int(prompt["level"]) == level
				)
				pool.shuffle()
				return pool
		)
		pools.shuffle()
		for i in quota:
			result.append(pools[i % pools.size()].pop_back())
	return result

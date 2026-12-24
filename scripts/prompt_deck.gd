extends RefCounted
## 質問の山札。フェーズごとに配り、ひと通り出し切るまで同じ質問を出さない。

const LEVELS := 3

## レベルごとの、言語別の山札の配列。
var _piles: Array = []


## まだ配っていない質問 (rest) と、配り直すための全部の質問 (all)。
class Pile:
	var all: Array
	var rest: Array = []

	func _init(prompts: Array) -> void:
		all = prompts

	## 続けて count 問を配っても重複しないよう、足りなければ残りの下に切り直した札を足す。
	func prepare(count: int) -> void:
		if rest.size() >= count:
			return
		var added := all.filter(func(prompt: Dictionary) -> bool: return not rest.has(prompt))
		added.shuffle()
		rest = added + rest


func _init(prompts: Array, languages: Array) -> void:
	for level in range(1, LEVELS + 1):
		_piles.append(languages.map(
			func(language: String) -> Pile:
				return Pile.new(prompts.filter(
					func(prompt: Dictionary) -> bool:
						return prompt["language"] == language and int(prompt["level"]) == level
				))
		))


## 易しい順に count 問を配る。言語が複数なら各レベルで交互に混ぜる。
func draw(count: int) -> Array:
	var result := []
	for level in LEVELS:
		var quota := count / LEVELS + (1 if level >= LEVELS - count % LEVELS else 0)
		var piles: Array = _piles[level].duplicate()
		piles.shuffle()
		for pile: Pile in piles:
			pile.prepare(ceili(float(quota) / piles.size()))
		for i in quota:
			result.append(piles[i % piles.size()].rest.pop_back())
	return result

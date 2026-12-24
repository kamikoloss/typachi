extends RefCounted
## data/prompts.json から質問を読み込む。

const PATH := "res://data/prompts.json"


static func load_all() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(PATH))

extends Control
## タイトル、ゲーム、結果の3画面を切り替える。

const PromptLibrary := preload("res://scripts/prompt_library.gd")
const GameSession := preload("res://scripts/game_session.gd")

const PROMPTS_PER_GAME := 9

var _languages: Array = ["ja", "en"]

@onready var _title: Control = %Title
@onready var _game: Control = %Game
@onready var _result: Control = %Result


func _ready() -> void:
	%MixedButton.pressed.connect(_start_game.bind(["ja", "en"]))
	%JapaneseButton.pressed.connect(_start_game.bind(["ja"]))
	%EnglishButton.pressed.connect(_start_game.bind(["en"]))
	%RetryButton.pressed.connect(func() -> void: _start_game(_languages))
	%TitleButton.pressed.connect(_show_title)
	_game.finished.connect(_show_result)
	_game.aborted.connect(_show_title)
	_show_title()


func _show_only(screen: Control) -> void:
	for each: Control in [_title, _game, _result]:
		each.visible = each == screen


func _show_title() -> void:
	_show_only(_title)
	%MixedButton.grab_focus()


func _start_game(languages: Array) -> void:
	_languages = languages
	_show_only(_game)
	_game.start(PromptLibrary.pick(PromptLibrary.load_all(), languages, PROMPTS_PER_GAME))


func _show_result(session: GameSession, exposed: bool) -> void:
	_show_only(_result)
	%ResultHeading.text = "正体がバレた!" if exposed else "潜入成功"
	%ResultHeading.modulate = Color("fb7185") if exposed else Color("5eead4")
	%RankLabel.text = "評価: " + _rank(session, exposed)
	%ResultScoreValue.text = str(session.score)
	%ResultAnswersValue.text = "%d / %d" % [session.completed_answers, session.prompts.size()]
	%ResultSpeedValue.text = "%.1f 打/秒" % session.keys_per_second()
	%ResultAccuracyValue.text = "%.1f %%" % (session.accuracy() * 100.0)
	%ResultMaxComboValue.text = str(session.max_combo)
	var pachinko: Array[int] = _game.pachinko_results()
	%ResultSpinsValue.text = "%d 回" % pachinko[0]
	%ResultJackpotsValue.text = "%d 回" % pachinko[1]
	%ResultPaidValue.text = "%d 玉" % pachinko[2]
	%RetryButton.grab_focus()


func _rank(session: GameSession, exposed: bool) -> String:
	if exposed:
		return "ただの人間"
	if session.completed_answers < session.prompts.size():
		return "通信が不安定な AI"
	if session.accuracy() >= 0.97 and session.keys_per_second() >= 5.0:
		return "本物より本物の LLM"
	if session.accuracy() >= 0.92:
		return "優秀な言語モデル"
	return "誤字の多い言語モデル"

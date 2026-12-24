extends Control
## タイトル、ゲーム、結果の3画面を切り替える。

const PromptDeck := preload("res://scripts/prompt_deck.gd")
const PromptLibrary := preload("res://scripts/prompt_library.gd")
const GameSession := preload("res://scripts/game_session.gd")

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
	_game.start(PromptDeck.new(PromptLibrary.load_all(), languages))


func _show_result(session: GameSession) -> void:
	_show_only(_result)
	%RankLabel.text = "評価: " + _rank(session.phase)
	%ResultPhaseValue.text = str(session.phase)
	%ResultScoreValue.text = str(session.score)
	%ResultAnswersValue.text = "%d 問" % session.completed_answers
	%ResultSpeedValue.text = "%.1f 打/秒" % session.keys_per_second()
	%ResultAccuracyValue.text = "%.1f %%" % (session.accuracy() * 100.0)
	%ResultMaxComboValue.text = str(session.max_combo)
	var pachinko: Array[int] = _game.pachinko_results()
	%ResultSpinsValue.text = "%d 回" % pachinko[0]
	%ResultJackpotsValue.text = "%d 回" % pachinko[1]
	%ResultPaidValue.text = "%d 玉" % pachinko[2]
	%RetryButton.grab_focus()


## 正体がバレたフェーズで決める。
func _rank(phase: int) -> String:
	if phase >= 6:
		return "本物より本物の LLM"
	if phase >= 4:
		return "優秀な言語モデル"
	if phase >= 2:
		return "誤字の多い言語モデル"
	return "ただの人間"

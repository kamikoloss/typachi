extends Control
## プレイ画面。入力と時間を GameSession に渡し、その状態を表示する。

signal finished(session: GameSession)
signal aborted

const GameSession := preload("res://scripts/game_session.gd")
const PachinkoMachine := preload("res://scripts/pachinko_machine.gd")
const PromptDeck := preload("res://scripts/prompt_deck.gd")

const PROMPTS_PER_PHASE := 9

## 質問を読むための猶予。先に打ち始めたらその時点で計測を始める。
const READING_SECONDS := 1.5
const NEXT_PROMPT_DELAY := 0.9
## フェーズの合間に、終わったことを見せる時間。
const NEXT_PHASE_DELAY := 2.0
const RESULT_DELAY := 1.2

const COLOR_ACCENT := Color("5eead4")
const COLOR_TEXT := Color("e6edf3")
const COLOR_DANGER := Color("fb7185")
const COLOR_WARNING := Color("fbbf24")

var session: GameSession

var _deck: PromptDeck
var _reading_left := 0.0
## 次の問題や結果へ移るまでの残り時間。0 以下なら待っていない。
var _transition_left := 0.0
## フェーズが終わり、次のフェーズを待っているか。
var _between_phases := false
var _shake_tween: Tween

@onready var _content: Control = %Content
@onready var _answer_panel: Control = %AnswerPanel


func _ready() -> void:
	%Pachinko.foretold.connect(%ForetellGlow.play)


## 最初のフェーズから始める。パチンコ台も初めの状態に戻す。
func start(deck: PromptDeck) -> void:
	_deck = deck
	session = GameSession.new()
	session.key_accepted.connect(_on_key_accepted)
	session.key_missed.connect(_on_key_missed)
	session.answer_completed.connect(_on_answer_completed)
	session.answer_timed_out.connect(_on_answer_timed_out)
	session.exposed.connect(_on_exposed)
	_transition_left = 0.0
	%Pachinko.reset()
	%ForetellGlow.hide()
	_start_phase()


## このプレイでの [回転数, 大当り, 出玉]。
func pachinko_results() -> Array[int]:
	var machine: PachinkoMachine = %Pachinko.machine
	return [machine.total_spins, machine.total_jackpots, machine.total_paid]


func _process(delta: float) -> void:
	if not visible or session == null:
		return
	if _transition_left > 0.0:
		_transition_left -= delta
		if _transition_left <= 0.0:
			_leave_prompt()
		return
	if _reading_left > 0.0:
		_reading_left -= delta
		if _reading_left <= 0.0:
			_begin_answer()
	else:
		session.advance(delta)
	_update_meters()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	var key := event as InputEventKey
	if key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		aborted.emit()
		return
	if key.unicode < 0x20 or key.unicode >= 0x7f or _transition_left > 0.0:
		return
	get_viewport().set_input_as_handled()
	if _reading_left > 0.0:
		_begin_answer()
	session.type_character(char(key.unicode))
	_update_text()
	_update_meters()


func _start_phase() -> void:
	_between_phases = false
	session.start_phase(_deck.draw(PROMPTS_PER_PHASE))
	%PhaseValue.text = str(session.phase)
	session.next_prompt()
	_show_prompt()


## 次のフェーズまでの合間。パチンコは動かし続ける。
func _finish_phase() -> void:
	_between_phases = true
	_transition_left = NEXT_PHASE_DELAY
	%AnswerText.text = "フェーズ %d 終了" % session.phase
	%AnswerText.modulate = COLOR_ACCENT
	%KanaText.clear()
	%RomajiText.clear()
	_set_status("次はフェーズ %d。制限時間が短くなります" % (session.phase + 1), COLOR_WARNING)


func _show_prompt() -> void:
	var prompt := session.current_prompt()
	_reading_left = READING_SECONDS
	%UserText.text = prompt["user"]
	%AnswerText.text = prompt["text"]
	%AnswerText.modulate = COLOR_TEXT
	%KanaText.visible = prompt["language"] == "ja"
	%ProgressValue.text = "%d / %d" % [session.index + 1, session.prompts.size()]
	_set_status("考え中…", COLOR_TEXT)
	_update_text()
	_update_meters()


func _begin_answer() -> void:
	_reading_left = 0.0
	_set_status("回答を生成中…", COLOR_ACCENT)


func _leave_prompt() -> void:
	if session.is_over:
		finished.emit(session)
	elif _between_phases:
		_start_phase()
	elif session.next_prompt():
		_show_prompt()
	else:
		_finish_phase()


func _update_text() -> void:
	var matcher := session.matcher
	var position := matcher.reading_position()
	_set_progress_text(%KanaText, matcher.reading.left(position), matcher.reading.substr(position), false)
	_set_progress_text(%RomajiText, matcher.typed, matcher.remaining(), true)


## 打った部分を色付きで、残りを通常色で表示する。mark_next なら次の1文字を強調する。
func _set_progress_text(label: RichTextLabel, done: String, rest: String, mark_next: bool) -> void:
	label.clear()
	label.push_color(COLOR_ACCENT.darkened(0.3))
	label.add_text(done)
	label.pop()
	if rest.is_empty():
		return
	if mark_next:
		label.push_bgcolor(COLOR_ACCENT)
		label.push_color(Color("0e1117"))
		label.add_text(rest[0])
		label.pop()
		label.pop()
		rest = rest.substr(1)
	label.add_text(rest)


func _update_meters() -> void:
	%ScoreValue.text = str(session.score)
	%ComboValue.text = "%d  ×%d" % [session.combo, session.multiplier()]
	%SpeedValue.text = "%.1f 打/秒" % session.keys_per_second()
	%AccuracyValue.text = "%.0f %%" % (session.accuracy() * 100.0)
	%SuspicionBar.value = session.suspicion
	%SuspicionValue.text = "%.0f %%" % session.suspicion
	%SuspicionBar.modulate = _level_color(session.suspicion / GameSession.MAX_SUSPICION)
	%SuspicionComment.text = _suspicion_comment()
	var time_ratio := session.time_left / session.time_limit
	%TimeBar.value = time_ratio
	%TimeBar.modulate = _level_color(1.0 - time_ratio)
	%TimeValue.text = "%.1f 秒" % session.time_left


func _level_color(level: float) -> Color:
	if level >= 0.75:
		return COLOR_DANGER
	if level >= 0.45:
		return COLOR_WARNING
	return COLOR_ACCENT


func _suspicion_comment() -> String:
	if session.suspicion >= 75.0:
		return "「中に誰かいる…?」"
	if session.suspicion >= 45.0:
		return "「なんか人間っぽい」"
	if session.suspicion >= 15.0:
		return "「ちょっと変かも」"
	return "「ふつうの AI だな」"


func _set_status(text: String, color: Color) -> void:
	%StatusText.text = text
	%StatusText.modulate = color


func _on_key_accepted() -> void:
	%Pachinko.launch()
	%KeySound.play()


func _on_key_missed() -> void:
	%MissSound.play()
	_flash(COLOR_DANGER)
	_shake()


func _on_answer_completed(perfect: bool) -> void:
	%CompleteSound.play()
	%AnswerText.modulate = COLOR_ACCENT
	_set_status("送信完了! ノーミス!" if perfect else "送信完了", COLOR_ACCENT)
	_transition_left = NEXT_PROMPT_DELAY


func _on_answer_timed_out() -> void:
	%TimeoutSound.play()
	_flash(COLOR_DANGER)
	_set_status("応答がタイムアウトしました", COLOR_DANGER)
	_transition_left = NEXT_PROMPT_DELAY


func _on_exposed() -> void:
	_set_status("「あなた、人間ですよね?」", COLOR_DANGER)
	_transition_left = RESULT_DELAY


func _flash(color: Color) -> void:
	_answer_panel.modulate = color
	create_tween().tween_property(_answer_panel, "modulate", Color.WHITE, 0.25)


func _shake() -> void:
	if _shake_tween:
		_shake_tween.kill()
	_shake_tween = create_tween()
	for offset: float in [8.0, -6.0, 3.0, 0.0]:
		_shake_tween.tween_property(_content, "position:x", offset, 0.04)

extends RefCounted
## 1プレイ分のルールと状態。画面には依存しない。

signal key_accepted
signal key_missed
signal answer_completed(perfect: bool)
signal answer_timed_out
signal ended(exposed: bool)

const TypingMatcher := preload("res://scripts/typing_matcher.gd")

const MAX_SUSPICION := 100.0
const SUSPICION_PER_MISS := 4.0
const SUSPICION_PER_TIMEOUT := 30.0
const RELIEF_PER_ANSWER := 6.0
const RELIEF_PER_PERFECT := 12.0

const BASE_SECONDS := 4.0
const SECONDS_PER_KEY_FIRST := 0.55
const SECONDS_PER_KEY_LAST := 0.34

const POINTS_PER_KEY := 10
const POINTS_PER_SECOND_LEFT := 20
const COMBO_PER_MULTIPLIER := 30
const MAX_MULTIPLIER := 4

var prompts: Array
var index := -1
var matcher: TypingMatcher
var time_limit := 0.0
var time_left := 0.0
var typing_seconds := 0.0
var suspicion := 0.0
var score := 0
var combo := 0
var max_combo := 0
var correct_keys := 0
var missed_keys := 0
var completed_answers := 0
var is_over := false

var _missed_in_answer := false


func _init(p_prompts: Array) -> void:
	prompts = p_prompts


func current_prompt() -> Dictionary:
	return prompts[index]


## 次の質問へ進む。残っていなければゲームを終える。
func next_prompt() -> bool:
	if is_over:
		return false
	if index + 1 >= prompts.size():
		_finish(false)
		return false
	index += 1
	matcher = TypingMatcher.new(current_prompt()["reading"])
	var progress := float(index) / maxf(prompts.size() - 1, 1)
	var per_key := lerpf(SECONDS_PER_KEY_FIRST, SECONDS_PER_KEY_LAST, progress)
	time_limit = BASE_SECONDS + matcher.remaining().length() * per_key
	time_left = time_limit
	_missed_in_answer = false
	return true


func type_character(character: String) -> void:
	if is_over or matcher == null or matcher.finished or time_left <= 0.0:
		return
	if not matcher.input(character):
		missed_keys += 1
		combo = 0
		_missed_in_answer = true
		key_missed.emit()
		_add_suspicion(SUSPICION_PER_MISS)
		return
	correct_keys += 1
	combo += 1
	max_combo = maxi(max_combo, combo)
	score += POINTS_PER_KEY * multiplier()
	key_accepted.emit()
	if matcher.finished:
		_complete_answer()


## 時間を進める。答えを打っている間だけ呼ぶ。
func advance(delta: float) -> void:
	if is_over or matcher == null or matcher.finished or time_left <= 0.0:
		return
	typing_seconds += minf(delta, time_left)
	time_left = maxf(time_left - delta, 0.0)
	if time_left <= 0.0:
		combo = 0
		answer_timed_out.emit()
		_add_suspicion(SUSPICION_PER_TIMEOUT)


func multiplier() -> int:
	return mini(1 + combo / COMBO_PER_MULTIPLIER, MAX_MULTIPLIER)


func keys_per_second() -> float:
	return correct_keys / typing_seconds if typing_seconds > 0.0 else 0.0


func accuracy() -> float:
	var total := correct_keys + missed_keys
	return float(correct_keys) / total if total > 0 else 0.0


func _complete_answer() -> void:
	completed_answers += 1
	score += int(time_left * POINTS_PER_SECOND_LEFT)
	suspicion = maxf(
		suspicion - (RELIEF_PER_ANSWER if _missed_in_answer else RELIEF_PER_PERFECT), 0.0
	)
	answer_completed.emit(not _missed_in_answer)


func _add_suspicion(amount: float) -> void:
	suspicion = minf(suspicion + amount, MAX_SUSPICION)
	if suspicion >= MAX_SUSPICION:
		_finish(true)


func _finish(exposed: bool) -> void:
	is_over = true
	ended.emit(exposed)

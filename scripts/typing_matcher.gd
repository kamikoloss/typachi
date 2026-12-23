extends RefCounted
## 1つの文に対する入力判定。
## 「し = shi / si」のような打ち分けを、ありうる候補を並行して追うことで受け付ける。

const RomajiTable := preload("res://scripts/romaji_table.gd")

var reading: String
var typed := ""
var finished := false

## 進行中の候補。各要素は [かなの開始位置, 打ち終えた後の位置, 残りのローマ字]。
## 先頭の候補がお手本の表示に使われる。
var _states: Array = []


func _init(p_reading: String) -> void:
	reading = p_reading
	_states = _expand(0)
	assert(not _states.is_empty(), "打てない文です: " + reading)


## 1文字入力する。正しければ true。間違いなら何も変えずに false。
func input(character: String) -> bool:
	if finished:
		return false
	var next_states := []
	var reached_end := false
	var matched := ""
	for state: Array in _states:
		var rest: String = state[2]
		if rest[0].to_lower() != character.to_lower():
			continue
		if matched.is_empty():
			matched = rest[0]
		if rest.length() > 1:
			next_states.append([state[0], state[1], rest.substr(1)])
		elif state[1] >= reading.length():
			reached_end = true
		else:
			next_states.append_array(_expand(state[1]))
	if not reached_end and next_states.is_empty():
		return false
	typed += matched
	finished = reached_end
	_states = [] if reached_end else next_states
	return true


## 打ち終えたかなの文字数。
func reading_position() -> int:
	return reading.length() if finished else int(_states[0][0])


## これから打つお手本のローマ字。
func remaining() -> String:
	if finished:
		return ""
	return _states[0][2] + _guide_from(_states[0][1])


func _expand(pos: int) -> Array:
	return RomajiTable.candidates(reading, pos).map(
		func(candidate: Array) -> Array: return [pos, pos + candidate[1], candidate[0]]
	)


func _guide_from(pos: int) -> String:
	var guide := ""
	while pos < reading.length():
		var best: Array = RomajiTable.candidates(reading, pos)[0]
		guide += best[0]
		pos += best[1]
	return guide

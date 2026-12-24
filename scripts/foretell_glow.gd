extends Control
## 先バレの合図。台を見ていなくても気づけるよう、画面全体のふちを光らせる。

const SECONDS := 2.0
const PULSES := 3
const DEPTH := 70.0
const COLOR := Color("ff2bd6")

var _tween: Tween


func play() -> void:
	if _tween:
		_tween.kill()
	show()
	_tween = create_tween()
	_tween.tween_method(_set_progress, 0.0, 1.0, SECONDS)
	_tween.tween_callback(hide)


## 明滅しながら、だんだん消える。
func _set_progress(progress: float) -> void:
	modulate.a = absf(sin(progress * PI * PULSES)) * (1.0 - progress * 0.5)


func _draw() -> void:
	var outer: Array[Vector2] = [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var inner: Array[Vector2] = [
		Vector2(DEPTH, DEPTH), Vector2(size.x - DEPTH, DEPTH),
		size - Vector2(DEPTH, DEPTH), Vector2(DEPTH, size.y - DEPTH),
	]
	var clear := Color(COLOR, 0.0)
	for i in 4:
		var next := (i + 1) % 4
		draw_polygon([outer[i], outer[next], inner[next], inner[i]], [COLOR, COLOR, clear, clear])

extends RigidBody2D
## 盤面を転がる玉。

const Layout := preload("res://scripts/pachinko_layout.gd")

const STUCK_SPEED := 20.0
const STUCK_SECONDS := 0.25

var _still_seconds := 0.0


func _physics_process(delta: float) -> void:
	_still_seconds = _still_seconds + delta if linear_velocity.length() < STUCK_SPEED else 0.0
	if _still_seconds > STUCK_SECONDS:
		# 釘の間に乗って止まった玉は、台を軽く叩いたように動かす。
		_still_seconds = 0.0
		linear_velocity = Vector2(randf_range(-160, 160), randf_range(-200, -80))


func _draw() -> void:
	draw_circle(Vector2.ZERO, Layout.BALL_RADIUS, Color("7c8798"), true, -1.0, true)
	draw_circle(Vector2(-0.6, -0.8), Layout.BALL_RADIUS * 0.76, Color("c3ccd9"), true, -1.0, true)
	draw_circle(Vector2(-1.8, -2.0), 1.5, Color.WHITE, true, -1.0, true)

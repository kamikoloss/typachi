extends Node2D
## パチンコの盤面。玉の物理と入賞の検出、盤面の描画を受け持つ。抽選はしない。

signal start_entered
signal gate_passed
signal chucker_entered
signal attacker_entered
signal pocket_entered
signal ball_lost

const Layout := preload("res://scripts/pachinko_layout.gd")
const Ball := preload("res://scripts/pachinko_ball.gd")

const GRAVITY_SCALE := 1.6
const NAIL_BOUNCE := 0.5
const WALL_BOUNCE := 0.2
## 左打ちはぶっこみ狙い、右打ちは打ち切り。
const LEFT_SPEED := Vector2(440, 540)
const RIGHT_SPEED := Vector2(1080, 1180)
const LANE_SPEED := 1500.0
const WARP_SECONDS := 0.5

const COLOR_FIELD := Color("251a45")
const COLOR_FIELD_EDGE := Color("120d24")
const COLOR_RAIL := Color("d9b75f")
const COLOR_NAIL := Color("f3d98b")
const COLOR_FRAME := Color("4a2a78")
const COLOR_FRAME_EDGE := Color("e879c8")
const COLOR_OPEN := Color("fbbf24")

## true なら玉を右側へ打ち出す。
var aim_right := false
var attacker_open := false:
	set(value):
		attacker_open = value
		_attacker_door.set_deferred("disabled", value)
		queue_redraw()
var chucker_open := false:
	set(value):
		chucker_open = value
		_chucker_door.set_deferred("disabled", value)
		queue_redraw()

## レーンを上っている玉の、進んだ距離。
var _lane_balls: Array[float] = []
## ワープとステージにいる玉。time は入ってからの秒数、fall は落ちる秒数。
var _stage_balls: Array[Dictionary] = []
var _balls: Array[Ball] = []
var _gated := {}
var _lane := Curve2D.new()
var _outline := Layout.field_outline()
var _nails: Array = []
var _attacker_door: CollisionShape2D
var _chucker_door: CollisionShape2D
var _windmill: RigidBody2D
var _ball_shape := CircleShape2D.new()
var _ball_material := PhysicsMaterial.new()

@onready var _front: Node2D = $Front


func _ready() -> void:
	for point in Layout.lane():
		_lane.add_point(point)
	_ball_shape.radius = Layout.BALL_RADIUS
	_ball_material.friction = 0.0
	_build_walls()
	_build_nails()
	_build_windmill()
	_front.draw.connect(_draw_front)


## 玉を1つ発射する。
func launch() -> void:
	# 同時に打っても重ならないよう、前の玉から間隔をあける。
	var start := 0.0
	if not _lane_balls.is_empty():
		start = minf(0.0, _lane_balls[-1] - Layout.BALL_RADIUS * 4.0)
	_lane_balls.append(start)


func clear_balls() -> void:
	for ball in _balls:
		ball.queue_free()
	_balls.clear()
	_lane_balls.clear()
	_stage_balls.clear()
	_gated.clear()


func _physics_process(delta: float) -> void:
	_advance_lane(delta)
	_advance_stage(delta)
	for ball: Ball in _balls.duplicate():
		_check_ball(ball)
	_front.queue_redraw()


func _advance_lane(delta: float) -> void:
	for i in _lane_balls.size():
		_lane_balls[i] += LANE_SPEED * delta
	var length := _lane.get_baked_length()
	while not _lane_balls.is_empty() and _lane_balls[0] >= length:
		_lane_balls.pop_front()
		var angle := deg_to_rad(Layout.LANE_EXIT_DEGREES + 3.0)
		var radial := -Vector2(cos(angle), sin(angle))
		var speed := RIGHT_SPEED if aim_right else LEFT_SPEED
		_spawn(
			Layout.RAIL_CENTER + radial * (Layout.RAIL_RADIUS - Layout.LANE_WIDTH / 2.0),
			radial.orthogonal() * -randf_range(speed.x, speed.y)
		)


func _advance_stage(delta: float) -> void:
	for entry: Dictionary in _stage_balls.duplicate():
		entry["time"] += delta
		if entry["time"] >= entry["fall"]:
			_stage_balls.erase(entry)
			_spawn(_stage_position(entry) + Vector2(0, 18), Vector2(randf_range(-14, 14), 30))


## ステージの上で左右に揺れながら、だんだん中央の溝に寄っていく。
func _stage_position(entry: Dictionary) -> Vector2:
	var time: float = entry["time"] - WARP_SECONDS
	var swing := exp(-time * 0.9) * cos(time * 4.2)
	return Layout.STAGE_CENTER + Vector2(-swing * Layout.STAGE_HALF_WIDTH, -absf(swing) * 7.0)


func _spawn(at: Vector2, velocity: Vector2) -> void:
	var ball := Ball.new()
	var shape := CollisionShape2D.new()
	shape.shape = _ball_shape
	ball.add_child(shape)
	ball.physics_material_override = _ball_material
	ball.gravity_scale = GRAVITY_SCALE
	ball.lock_rotation = true
	ball.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	ball.linear_damp = 0.15
	ball.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	ball.position = at
	ball.linear_velocity = velocity
	$Balls.add_child(ball)
	_balls.append(ball)


func _remove(ball: Ball) -> void:
	_balls.erase(ball)
	_gated.erase(ball)
	ball.queue_free()


func _check_ball(ball: Ball) -> void:
	var at := ball.position
	if Layout.START.has_point(at):
		_remove(ball)
		start_entered.emit()
	elif Layout.WARP.has_point(at):
		_remove(ball)
		_stage_balls.append({"time": 0.0, "fall": WARP_SECONDS + randf_range(1.0, 3.6)})
	elif attacker_open and _in_door(at, Layout.ATTACKER_X):
		_remove(ball)
		attacker_entered.emit()
	elif chucker_open and _in_door(at, Layout.CHUCKER_X):
		_remove(ball)
		chucker_entered.emit()
	elif Layout.GATE.has_point(at):
		if not _gated.has(ball):
			_gated[ball] = true
			gate_passed.emit()
	elif at.y > Layout.OUT_Y or not Rect2(Vector2.ZERO, Layout.SIZE).has_point(at):
		_remove(ball)
		ball_lost.emit()
	elif Layout.POCKETS.any(func(pocket: Rect2) -> bool: return pocket.has_point(at)):
		_remove(ball)
		pocket_entered.emit()


func _in_door(at: Vector2, door: Vector2) -> bool:
	if at.x < door.x or at.x > door.y:
		return false
	var depth := at.y - Layout.slope_point(at.x).y
	return depth > -3.0 and depth < 24.0


func _build_walls() -> void:
	var body := _static_body(WALL_BOUNCE)
	for i in _outline.size():
		_add_segment(body, _outline[i], _outline[(i + 1) % _outline.size()])
	var frame := CollisionPolygon2D.new()
	frame.polygon = Layout.CENTER_FRAME
	body.add_child(frame)
	for cup: Rect2 in [Layout.START] + Layout.POCKETS:
		_add_segment(body, cup.position + Vector2(-1, 0), Vector2(cup.position.x - 1, cup.end.y))
		_add_segment(body, Vector2(cup.end.x + 1, cup.position.y), cup.end + Vector2(1, 0))
	for line: Array in Layout.rolling_lines():
		_add_segment(body, line[0], line[1])
	_attacker_door = _add_door(body, Layout.ATTACKER_X)
	_chucker_door = _add_door(body, Layout.CHUCKER_X)


func _build_nails() -> void:
	var body := _static_body(NAIL_BOUNCE)
	var shape := CircleShape2D.new()
	shape.radius = Layout.NAIL_RADIUS
	for group: Array in Layout.nails().values():
		_nails.append_array(group)
	for nail: Vector2 in _nails:
		var collision := CollisionShape2D.new()
		collision.shape = shape
		collision.position = nail
		body.add_child(collision)


func _build_windmill() -> void:
	_windmill = RigidBody2D.new()
	_windmill.position = Layout.WINDMILL
	_windmill.gravity_scale = 0.0
	_windmill.mass = 0.6
	_windmill.angular_damp = 1.2
	_windmill.physics_material_override = _ball_material
	for i in 2:
		var blade := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(20, 2.4)
		blade.shape = shape
		blade.rotation = PI / 2.0 * i
		_windmill.add_child(blade)
	add_child(_windmill)
	var axis := PinJoint2D.new()
	axis.position = Layout.WINDMILL
	add_child(axis)
	axis.node_a = axis.get_path_to(_static_body(0.0))
	axis.node_b = axis.get_path_to(_windmill)


func _static_body(bounce: float) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.0
	body.physics_material_override.bounce = bounce
	add_child(body)
	return body


func _add_segment(body: StaticBody2D, from: Vector2, to: Vector2) -> CollisionShape2D:
	var shape := SegmentShape2D.new()
	shape.a = from
	shape.b = to
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	return collision


func _add_door(body: StaticBody2D, door: Vector2) -> CollisionShape2D:
	return _add_segment(body, Layout.slope_point(door.x), Layout.slope_point(door.y))


func _draw() -> void:
	draw_colored_polygon(_outline, COLOR_FIELD)
	for i in 5:
		draw_circle(Vector2(270, 300), 250.0 - i * 44.0, Color(0.55, 0.3, 0.85, 0.05), true, -1.0, true)
	_draw_rails()
	_draw_cups()
	_draw_slope()
	draw_colored_polygon(Layout.CENTER_FRAME, COLOR_FRAME)
	var edge := Layout.CENTER_FRAME.duplicate()
	edge.append(edge[0])
	draw_polyline(edge, COLOR_FRAME_EDGE, 2.5, true)
	draw_rect(Layout.WARP, Color("0b0716"))
	draw_rect(Layout.WARP, COLOR_FRAME_EDGE, false, 1.5)
	draw_arc(
		Layout.STAGE_CENTER + Vector2(0, -232), 238.0, PI / 2 - 0.33, PI / 2 + 0.33, 20,
		Color("8be9fd"), 3.0, true
	)
	for nail: Vector2 in _nails:
		draw_circle(nail + Vector2(1, 1.5), 1.8, Color(0, 0, 0, 0.45), true, -1.0, true)
		draw_circle(nail, 1.8, COLOR_NAIL, true, -1.0, true)


func _draw_rails() -> void:
	var outer := PackedVector2Array(_lane.get_baked_points())
	draw_polyline(outer, COLOR_FIELD_EDGE, Layout.LANE_WIDTH, true)
	draw_polyline(Layout.rail_arc(0.0, 180.0, -1.0), COLOR_RAIL, 3.0, true)
	draw_polyline(Layout.outer_rail_left(), COLOR_RAIL, 3.0, true)
	draw_line(Vector2(533, 270), Vector2(533, 400), COLOR_RAIL, 3.0, true)
	var inner := _outline.slice(_outline.size() - 41)
	inner.append_array(Layout.rail_arc(0.0, Layout.LANE_EXIT_DEGREES, Layout.LANE_WIDTH))
	draw_polyline(inner, COLOR_RAIL, 2.0, true)
	draw_circle(Vector2(270, 622), 13.0, Color("05030a"), true, -1.0, true)


func _draw_cups() -> void:
	for pocket in Layout.POCKETS:
		_draw_cup(pocket, Color("60a5fa"))
	_draw_cup(Layout.START.grow_individual(0, 0, 0, 6), Color("fb7185"))
	draw_rect(Rect2(Layout.GATE.position + Vector2(0, -2), Vector2(24, 14)), Color("34d399", 0.35))
	draw_rect(Rect2(Layout.GATE.position + Vector2(0, -2), Vector2(24, 14)), Color("34d399"), false, 1.5)


func _draw_cup(cup: Rect2, color: Color) -> void:
	var body := cup.grow_individual(3, 0, 3, 3)
	draw_rect(body, color)
	draw_rect(cup, Color("0b0716"))


func _draw_slope() -> void:
	for door: Array in [
		[Layout.ATTACKER_X, attacker_open, Color("f472b6")],
		[Layout.CHUCKER_X, chucker_open, Color("38bdf8")],
	]:
		var from := Layout.slope_point(door[0].y)
		var to := Layout.slope_point(door[0].x)
		var pocket: PackedVector2Array = [from, to, to + Vector2(0, 26), from + Vector2(0, 26)]
		draw_colored_polygon(pocket, COLOR_OPEN if door[1] else Color(door[2]).darkened(0.55))
		if door[1]:
			var inner: PackedVector2Array = [
				from + Vector2(-4, 1), to + Vector2(4, -1), to + Vector2(4, 21), from + Vector2(-4, 21)
			]
			draw_colored_polygon(inner, Color("0b0716"))
		else:
			draw_line(from, to, door[2], 3.0, true)


func _draw_front() -> void:
	for distance in _lane_balls:
		if distance >= 0.0:
			_draw_ball(_lane.sample_baked(distance))
	for entry in _stage_balls:
		if entry["time"] > WARP_SECONDS:
			_draw_ball(_stage_position(entry))
	_front.draw_set_transform(Layout.WINDMILL, _windmill.rotation)
	for i in 4:
		var tip := Vector2.from_angle(PI / 2.0 * i) * 10.0
		_front.draw_line(Vector2.ZERO, tip, Color("f472b6"), 3.0, true)
	_front.draw_circle(Vector2.ZERO, 3.0, COLOR_NAIL, true, -1.0, true)
	_front.draw_set_transform(Vector2.ZERO)


func _draw_ball(at: Vector2) -> void:
	_front.draw_circle(at, Layout.BALL_RADIUS, Color("7c8798"), true, -1.0, true)
	_front.draw_circle(at + Vector2(-0.8, -1), Layout.BALL_RADIUS * 0.7, Color("d5dce6"), true, -1.0, true)

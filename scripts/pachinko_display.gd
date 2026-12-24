extends Control
## 盤面中央の液晶。PachinkoMachine の状態をそのまま描く。

const Machine := preload("res://scripts/pachinko_machine.gd")

const BOLD := preload("res://fonts/bold.tres")
const REGULAR := preload("res://fonts/regular.tres")

const DIGIT_COLORS: Array[Color] = [
	Color("fb7185"), Color("60a5fa"), Color("f87171"), Color("34d399"),
	Color("fb923c"), Color("a78bfa"), Color("fbbf24"),
]
const REEL_SPEED := 14.0
const SLOW_REEL_SPEED := 2.2
const DIGIT_SIZE := 96
const DIGIT_STEP := 118.0
const REEL_Y := 112.0

var machine: Machine
## RUSH が終わった直後に結果を見せる残り時間。
var result_left := 0.0

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	result_left = maxf(result_left - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	if machine == null:
		return
	_draw_background()
	if machine.in_bonus():
		_draw_bonus()
	else:
		_draw_reels()
		if machine.in_rush:
			_draw_rush_info()
		elif result_left > 0.0:
			_draw_rush_result()
		_draw_reach()
	_draw_holds()
	_draw_v_stocks()


func _draw_background() -> void:
	var top := Color("3b2a7a")
	var bottom := Color("c0568f")
	if machine.in_bonus():
		top = Color("b45309")
		bottom = Color("fbbf24")
	elif machine.in_rush:
		top = Color("7f1d4f")
		bottom = Color("f43f5e")
	elif _is_reaching():
		top = Color("0f172a")
		bottom = Color("7c3aed")
	draw_polygon(
		[Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], [top, top, bottom, bottom]
	)
	var center := Vector2(size.x / 2.0, 118)
	var active := machine.in_bonus() or machine.in_rush or _is_reaching()
	var turn := _time * (0.5 if active else 0.08)
	for i in 12:
		var angle := TAU * i / 12.0 + turn
		draw_colored_polygon(
			[center, center + Vector2.from_angle(angle) * 260, center + Vector2.from_angle(angle + 0.26) * 260],
			Color(1, 1, 1, 0.1 if active else 0.05)
		)


func _is_reaching() -> bool:
	return (
		machine.phase == Machine.Phase.SPIN and machine.is_reach
		and machine.spin_elapsed() >= machine.reach_time()
	)


func _draw_reels() -> void:
	for i in 3:
		var x := size.x * (0.19 + 0.31 * i)
		var turns := _reel_turns(i)
		var whole := floori(turns)
		for k in range(-1, 3):
			var digit := posmod(machine.digits[i] - 1 - (whole + k), Machine.DIGITS) + 1
			var y := REEL_Y + (turns - whole - k) * DIGIT_STEP
			if absf(y - REEL_Y) < DIGIT_STEP * 1.3:
				_draw_digit(digit, Vector2(x, y), turns > 0.0)


## 止まるまでに図柄があと何個ぶん動くか。リーチ中の中図柄は終わりだけゆっくり動かす。
func _reel_turns(index: int) -> float:
	if machine.phase != Machine.Phase.SPIN:
		return 0.0
	var left := machine.stop_time(index) - machine.spin_elapsed()
	if left <= 0.0:
		return 0.0
	if index == 1 and machine.is_reach:
		var slow := 1.2 if machine.in_rush else 3.0
		return minf(left, slow) * SLOW_REEL_SPEED + maxf(left - slow, 0.0) * REEL_SPEED
	return left * REEL_SPEED


func _draw_digit(digit: int, at: Vector2, moving: bool) -> void:
	var alpha := 0.7 if moving else 1.0
	_text(str(digit), at + Vector2(0, DIGIT_SIZE * 0.36), DIGIT_SIZE, Color(DIGIT_COLORS[digit - 1], alpha), 14)


func _draw_reach() -> void:
	if machine.phase == Machine.Phase.SPIN and machine.is_ceiling:
		var size_now := int(28 * (1.0 + 0.08 * sin(_time * 14.0)))
		_text("天井到達!", Vector2(size.x / 2.0, 34), size_now, Color("fde047"), 10)
		_text("大当り確定", Vector2(size.x / 2.0, 200), 22, Color.WHITE, 9)
		return
	if _is_reaching() and machine.is_v_release:
		_text("V ストック発動!", Vector2(size.x / 2.0, 34), 26, Color("fde047"), 10)
		return
	if not _is_reaching():
		if machine.phase == Machine.Phase.SPIN and machine.is_foretold:
			_text("先バレ!", Vector2(size.x / 2.0, 34), 28, Color("fde047"), 10)
		return
	var pulse := 1.0 + 0.08 * sin(_time * 14.0)
	_text("リーチ!", Vector2(size.x / 2.0, 34), int(28 * pulse), Color("fde047"), 10)


func _draw_rush_info() -> void:
	if not _is_reaching():
		_text("妄想 RUSH", Vector2(size.x / 2.0, 30), 24, Color("fde047"), 9)
	_text("右打ち >>", Vector2(size.x - 52, 200), 15, Color.WHITE, 6)
	_text("残り %d 回" % machine.rush_spins_left, Vector2(58, 200), 17, Color.WHITE, 6)


func _draw_rush_result() -> void:
	_text("RUSH 終了", Vector2(size.x / 2.0, 28), 20, Color.WHITE, 8)
	_text("%d 連 / %d 玉" % [machine.chain, machine.chain_paid], Vector2(size.x / 2.0, 200), 20, Color("fde047"), 8)


func _draw_bonus() -> void:
	var middle := size.x / 2.0
	match machine.phase:
		Machine.Phase.FANFARE:
			var pulse := 1.0 + 0.06 * sin(_time * 12.0)
			_text("大当り", Vector2(middle, 92), int(62 * pulse), Color("ef4444"), 16)
			_text("%d%d%d" % [machine.digits[0], machine.digits[1], machine.digits[2]], Vector2(middle, 150), 46, DIGIT_COLORS[machine.digits[0] - 1], 14)
			var stocked := machine.is_ceiling
			_text("V ストック獲得!" if stocked else "右を狙え! >>", Vector2(middle, 194), 22, Color.WHITE, 9)
		Machine.Phase.ENDING:
			_text("妄想 RUSH", Vector2(middle, 88), 42, Color("ef4444"), 14)
			_text("突入!", Vector2(middle, 142), 42, Color("ef4444"), 14)
			_text("%d 回転以内に当てろ" % Machine.RUSH_SPINS, Vector2(middle, 190), 18, Color.WHITE, 8)
		_:
			_text("ROUND %d / %d" % [machine.round_number, Machine.ROUNDS], Vector2(middle, 48), 26, Color.WHITE, 10)
			_text("%d" % machine.chain_paid, Vector2(middle, 128), 64, Color("ef4444"), 16)
			for i in Machine.COUNT_PER_ROUND:
				var at := Vector2(middle + (i - 4.5) * 19.0, 162)
				draw_circle(at, 7.0, Color("1c1030"), true, -1.0, true)
				if i < machine.round_count:
					draw_circle(at, 5.5, Color.WHITE, true, -1.0, true)
			_text("%d 連目   右打ち >>" % machine.chain, Vector2(middle, 200), 17, Color.WHITE, 7)


func _draw_holds() -> void:
	draw_rect(Rect2(0, size.y - 24, size.x, 24), Color(0.04, 0.03, 0.09, 0.75))
	for i in Machine.MAX_HOLDS:
		var at := Vector2(size.x / 2.0 + (i - 1.5) * 26.0, size.y - 12)
		draw_circle(at, 7.0, Color(1, 1, 1, 0.15), true, -1.0, true)
		if i < machine.holds.size():
			var foretold := machine.holds[i].foretold
			if foretold:
				draw_circle(at, 10.0 + 1.5 * sin(_time * 8.0), Color("fde047"), true, -1.0, true)
			draw_circle(at, 8.0 if foretold else 6.0, Color("ef4444") if foretold else Color("f0abfc"), true, -1.0, true)
			draw_circle(at + Vector2(-2, -2), 1.8, Color.WHITE, true, -1.0, true)


func _draw_v_stocks() -> void:
	if machine.v_stocks <= 0:
		return
	var at := Vector2(20, size.y - 12)
	draw_circle(at, 10.0, Color("fbbf24"), true, -1.0, true)
	_text("V", at + Vector2(0, 6), 18, Color.WHITE, 5)
	_text("×%d" % machine.v_stocks, at + Vector2(24, 5), 15, Color.WHITE, 5)


## at は文字の下線の中央。
func _text(text: String, at: Vector2, font_size: int, color: Color, outline: int) -> void:
	var font: Font = BOLD if font_size >= 18 else REGULAR
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var from := at - Vector2(width / 2.0, 0)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Color("140a24", color.a))
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

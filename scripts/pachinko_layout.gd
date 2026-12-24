extends RefCounted
## 盤面の寸法と釘の配置。座標は盤面の左上が原点で、玉の直径 11 mm をおよそ 11 px としている。
## 釘調整はこのファイルだけで済む。

const SIZE := Vector2(540, 646)
const BALL_RADIUS := 5.5
const NAIL_RADIUS := 1.2

## 外レール。上半分は円、左右はまっすぐ、下はアウト口へ向かう楕円。
const RAIL_CENTER := Vector2(270, 270)
const RAIL_RADIUS := 262.0
const LANE_WIDTH := 16.0
## 発射された玉がレールを離れる位置 (左を 0 度とした角度)。
const LANE_EXIT_DEGREES := 32.0
const SIDE_BOTTOM := 400.0
const FLOOR_DEPTH := 228.0
const OUT_Y := 612.0

const WINDMILL := Vector2(97, 398)

## 液晶を囲むセンター役物。
const CENTER_FRAME: PackedVector2Array = [
	Vector2(128, 175), Vector2(150, 142), Vector2(200, 118), Vector2(273, 98),
	Vector2(346, 118), Vector2(396, 142), Vector2(418, 175), Vector2(418, 392),
	Vector2(350, 418), Vector2(190, 418), Vector2(128, 392),
]
const SCREEN := Rect2(145, 150, 256, 232)

## ワープ入口に入った玉はステージで揺れてから、ヘソの真上あたりに落ちる。
const WARP := Rect2(114, 262, 18, 20)
const STAGE_CENTER := Vector2(270, 408)
const STAGE_HALF_WIDTH := 72.0

const START := Rect2(262, 498, 16, 14)
const GATE := Rect2(464, 292, 24, 8)
const POCKETS: Array[Rect2] = [
	Rect2(70, 490, 16, 12), Rect2(92, 524, 16, 12), Rect2(134, 548, 16, 12),
]

## 右打ちの坂。扉は坂の一部で、閉じている間は玉が上を転がる。
const SLOPE_FROM := Vector2(528, 402)
const SLOPE_TO := Vector2(402, 454)
const ATTACKER_X := Vector2(450, 508)
const CHUCKER_X := Vector2(407, 442)


static func slope_point(x: float) -> Vector2:
	return SLOPE_FROM.lerp(SLOPE_TO, (SLOPE_FROM.x - x) / (SLOPE_FROM.x - SLOPE_TO.x))


## 釘の名前ごとの座標。
static func nails() -> Dictionary:
	return {
		"天釘": _line(Vector2(176, 66), Vector2(184, 93), 4),
		"ぶっこみ": [Vector2(112, 96), Vector2(120, 102), Vector2(62, 150), Vector2(68, 158)],
		"ヨロイ釘": _line(Vector2(125, 180), Vector2(118, 252), 9),
		"ワープ釘": [Vector2(110, 260), Vector2(110, 281), Vector2(114, 285), Vector2(122, 290)],
		"バラ釘": [
			Vector2(84, 178), Vector2(91, 184), Vector2(48, 196), Vector2(55, 202),
			Vector2(76, 222), Vector2(83, 217), Vector2(90, 212),
			Vector2(40, 244), Vector2(47, 250), Vector2(54, 256),
			Vector2(80, 262), Vector2(87, 268), Vector2(64, 292), Vector2(71, 287),
			Vector2(42, 306), Vector2(92, 312), Vector2(99, 318),
		],
		"ハカマ": (
			_line(Vector2(46, 338), Vector2(78, 374), 6)
			+ _line(Vector2(122, 338), Vector2(114, 374), 5)
		),
		"道釘": (
			_line(Vector2(112, 448), Vector2(168, 466), 7)
			+ _line(Vector2(188, 471.5), Vector2(232, 484), 6)
		),
		"道釘 (右)": _line(Vector2(334, 476), Vector2(308, 484), 4),
		"ジャンプ釘": [Vector2(243, 485), Vector2(297, 485)],
		"命釘": [Vector2(261, 490), Vector2(279, 490)],
		"左下": (
			[Vector2(52, 436), Vector2(59, 442), Vector2(71, 483), Vector2(85, 483), Vector2(93, 517), Vector2(107, 517)]
			+ [Vector2(135, 541), Vector2(149, 541), Vector2(118, 498), Vector2(125, 503)]
			+ [Vector2(160, 508), Vector2(168, 514), Vector2(204, 520), Vector2(212, 515)]
		),
		"右打ち": [
			Vector2(509, 170), Vector2(502, 177), Vector2(495, 184), Vector2(446, 190), Vector2(453, 196),
			Vector2(476, 214), Vector2(483, 209), Vector2(510, 232), Vector2(436, 238),
			Vector2(462, 244), Vector2(469, 250), Vector2(502, 326), Vector2(509, 320),
			Vector2(476, 346), Vector2(483, 352),
		] + _line(Vector2(421, 334), Vector2(456, 380), 7),
		"スルー": (
			_line(Vector2(438, 266), Vector2(462, 288), 4)
			+ _line(Vector2(514, 266), Vector2(490, 288), 4)
			+ [Vector2(462, 302), Vector2(490, 302)]
		),
		"右打ちの坂": _slope_nails(),
		"右下": (
			_line(Vector2(384, 434), Vector2(384, 490), 7)
			+ [Vector2(420, 520), Vector2(428, 515), Vector2(350, 524), Vector2(342, 519)]
			+ [Vector2(456, 498), Vector2(464, 493), Vector2(320, 556), Vector2(220, 560)]
		),
	}


## 釘の列の上を玉がなめらかに転がるための線 [始点, 終点]。
## 釘だけだと玉が釘と釘の間のくぼみで止まるので、釘の頭より少し低い位置に見えない床を張る。
static func rolling_lines() -> Array:
	var lines := [
		[Vector2(112, 448), Vector2(168, 466)],
		[Vector2(188, 471.5), Vector2(232, 484)],
		[Vector2(232, 484), Vector2(243, 485)],
		[Vector2(334, 476), Vector2(308, 484)],
		[Vector2(308, 484), Vector2(297, 485)],
		[Vector2(128, 322), Vector2(122, 338)],
		[Vector2(515, 164), Vector2(495, 184)],
		[Vector2(418, 330), Vector2(456, 380)],
		[Vector2(532, slope_point(532).y), slope_point(ATTACKER_X.y)],
		[slope_point(ATTACKER_X.x), slope_point(CHUCKER_X.y)],
		[slope_point(CHUCKER_X.x), slope_point(402)],
	]
	return lines.map(func(line: Array) -> Array:
		return line.map(func(point: Vector2) -> Vector2: return point - Vector2(0, NAIL_RADIUS * 0.6))
	)


static func _line(from: Vector2, to: Vector2, count: int) -> Array:
	return range(count).map(
		func(i: int) -> Vector2: return from.lerp(to, float(i) / (count - 1))
	)


static func _slope_nails() -> Array:
	var points := []
	for ends: Vector2 in [Vector2(524, ATTACKER_X.y), Vector2(ATTACKER_X.x, CHUCKER_X.y), Vector2(CHUCKER_X.x, 402)]:
		var count := maxi(ceili((ends.x - ends.y) / 9.0) + 1, 2)
		points.append_array(_line(slope_point(ends.x), slope_point(ends.y), count))
	return points


## 外レールの内側をたどる線。inset だけ内側にずらす。
static func rail_arc(from_degrees: float, to_degrees: float, inset: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := maxi(ceili(absf(to_degrees - from_degrees) / 3.0), 1)
	for i in steps + 1:
		var angle := deg_to_rad(lerpf(from_degrees, to_degrees, float(i) / steps))
		points.append(RAIL_CENTER - Vector2(cos(angle), sin(angle)) * (RAIL_RADIUS - inset))
	return points


static func _floor_arc(inset_left: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 41:
		var angle := PI * i / 40.0
		var x := cos(angle)
		var radius := RAIL_RADIUS - (inset_left if x < 0.0 else 0.0)
		points.append(Vector2(RAIL_CENTER.x + x * radius, SIDE_BOTTOM + sin(angle) * FLOOR_DEPTH))
	return points


## 玉が動ける範囲の外周。発射レーンは含まない。
static func field_outline() -> PackedVector2Array:
	var points := rail_arc(0.0, LANE_EXIT_DEGREES, LANE_WIDTH)
	points.append_array(rail_arc(LANE_EXIT_DEGREES, 180.0, 0.0))
	points.append_array(_floor_arc(LANE_WIDTH))
	return points


## 発射された玉が通るレーンの中心線。
static func lane() -> PackedVector2Array:
	var points := _lane_bottom(LANE_WIDTH / 2.0)
	points.append_array(rail_arc(0.0, LANE_EXIT_DEGREES, LANE_WIDTH / 2.0))
	return points


## 発射レーンの外側のレール。
static func outer_rail_left() -> PackedVector2Array:
	var points := _lane_bottom(0.0)
	points.append(RAIL_CENTER - Vector2(RAIL_RADIUS, 0))
	return points


static func _lane_bottom(inset: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 17:
		var angle := PI * (0.66 + 0.34 * i / 16.0)
		points.append(Vector2(
			RAIL_CENTER.x + cos(angle) * (RAIL_RADIUS - inset),
			SIDE_BOTTOM + sin(angle) * (FLOOR_DEPTH + LANE_WIDTH - inset)
		))
	return points

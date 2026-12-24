extends Control
## 右画面のパチンコ台。盤面の入賞を抽選につなぎ、データ表示器を更新する。
## 台の状態はフェーズをまたいで続き、reset で最初に戻る。

signal foretold

const Machine := preload("res://scripts/pachinko_machine.gd")

const RESULT_SECONDS := 3.5

var machine: Machine

@onready var _board: Node2D = %Board
@onready var _display: Control = %Display


func _ready() -> void:
	_board.start_entered.connect(_on_start_entered)
	_board.chucker_entered.connect(func() -> void: machine.enter_chucker())
	_board.pocket_entered.connect(func() -> void: machine.enter_pocket())
	_board.gate_passed.connect(func() -> void: machine.pass_gate())
	_board.attacker_entered.connect(_on_attacker_entered)
	visibility_changed.connect(_update_running)
	reset()
	_update_running()


## 台を最初の状態に戻す。
func reset() -> void:
	machine = Machine.new()
	machine.foretold.connect(_on_foretold)
	machine.reach_started.connect(func() -> void: %ReachSound.play())
	machine.jackpot_started.connect(func() -> void: %JackpotSound.play())
	machine.rush_ended.connect(func() -> void: _display.result_left = RESULT_SECONDS)
	_display.machine = machine
	_display.result_left = 0.0
	_board.clear_balls()
	for sound: AudioStreamPlayer in [%StartSound, %PayoutSound, %ReachSound, %ForetellSound, %JackpotSound]:
		sound.stop()


## 玉を1つ打ち出す。
func launch() -> void:
	_board.launch()


func _physics_process(delta: float) -> void:
	machine.advance(delta)
	_board.aim_right = machine.aims_right()
	if _board.attacker_open != machine.attacker_open():
		_board.attacker_open = machine.attacker_open()
	if _board.chucker_open != machine.chucker_open():
		_board.chucker_open = machine.chucker_open()


func _process(_delta: float) -> void:
	%SpinsValue.text = str(machine.spins_since_hit)
	%CeilingValue.text = "あと %d" % machine.spins_to_ceiling()
	%JackpotsValue.text = str(machine.total_jackpots)
	%PaidValue.text = str(machine.total_paid)
	%ModeValue.text = _mode_text()
	%ModeValue.modulate = Color("fbbf24") if machine.aims_right() else Color("8b9bb0")


func _mode_text() -> String:
	if machine.in_bonus():
		return "大当り中"
	return "RUSH" if machine.in_rush else "通常 1/99"


## 隠れている間は台を止める。
func _update_running() -> void:
	process_mode = PROCESS_MODE_INHERIT if is_visible_in_tree() else PROCESS_MODE_DISABLED


func _on_start_entered() -> void:
	%StartSound.play()
	machine.enter_start()


func _on_foretold() -> void:
	%ForetellSound.play()
	foretold.emit()


func _on_attacker_entered() -> void:
	%PayoutSound.play()
	machine.enter_attacker()

extends Control
## 右画面のパチンコ台。盤面の入賞を抽選につなぎ、データ表示器を更新する。
## 台の状態はプレイをまたいで残り、回転数や RUSH、V ストックなどはファイルに保存してゲームを閉じても残す。

signal foretold

const Machine := preload("res://scripts/pachinko_machine.gd")

const RESULT_SECONDS := 3.5
const SAVE_PATH := "user://pachinko.cfg"
const SAVE_SECTION := "machine"

var machine := Machine.new()

@onready var _board: Node2D = %Board
@onready var _display: Control = %Display


func _ready() -> void:
	_load_machine()
	_display.machine = machine
	_board.start_entered.connect(_on_start_entered)
	_board.chucker_entered.connect(machine.enter_chucker)
	_board.pocket_entered.connect(machine.enter_pocket)
	_board.gate_passed.connect(machine.pass_gate)
	_board.attacker_entered.connect(_on_attacker_entered)
	machine.foretold.connect(_on_foretold)
	machine.reach_started.connect(func() -> void: %ReachSound.play())
	machine.jackpot_started.connect(func() -> void: %JackpotSound.play())
	machine.rush_ended.connect(func() -> void: _display.result_left = RESULT_SECONDS)
	# 強制終了でも天井までの回転数が消えないよう、変動と大当りのたびに保存する。
	machine.spin_started.connect(_save_machine)
	machine.jackpot_started.connect(_save_machine)
	machine.rush_ended.connect(_save_machine)
	visibility_changed.connect(_update_running)
	_update_running()


func _exit_tree() -> void:
	_save_machine()


## 玉を1つ打ち出す。
func launch() -> void:
	_board.launch()


func clear_balls() -> void:
	_board.clear_balls()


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


func _load_machine() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK or not file.has_section(SAVE_SECTION):
		return
	var saved := {}
	for key in file.get_section_keys(SAVE_SECTION):
		saved[key] = file.get_value(SAVE_SECTION, key)
	machine.restore(saved)


func _save_machine() -> void:
	var file := ConfigFile.new()
	var state := machine.to_save()
	for key: String in state:
		file.set_value(SAVE_SECTION, key, state[key])
	var error := file.save(SAVE_PATH)
	if error != OK:
		push_warning("台の状態を保存できません: " + error_string(error))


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

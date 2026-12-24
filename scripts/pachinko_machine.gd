extends RefCounted
## パチンコの抽選と進行。盤面や画面には依存しない。
##
## 通常時は 1/99 で抽選する。当たると必ず RUSH に入り、RUSH は決まった回転数のうちに
## もう一度当たれば継続する (ST)。1 回転ごとの確率は、継続率がちょうど CONTINUE_RATE になる値にする。
## 通常時に CEILING_SPINS 回はずれると天井で、次の変動が必ず当たり、V ストックが付く。
## V ストックがあると、RUSH の最後の変動がはずれるときに 1 個使って当たりに変える。

## 先バレ。期待度の高い保留が入った瞬間に出る。
signal foretold
signal spin_started
signal spin_stopped
signal reach_started
signal jackpot_started
signal round_started
signal rush_started
signal rush_ended
signal paid(balls: int)

enum Phase { IDLE, SPIN, SETTLE, FANFARE, ROUND, INTERVAL, ENDING }

const NORMAL_ODDS := 1.0 / 99.0
const CONTINUE_RATE := 0.75
const RUSH_SPINS := 20
## 3 倍ハマり。1/99 をこの回数続けてはずす確率は約 4.9%。
const CEILING_SPINS := 99 * 3
const CEILING_V_STOCKS := 1

const MAX_HOLDS := 4
const ROUNDS := 3
const COUNT_PER_ROUND := 10
const ROUND_SECONDS := 25.0
const CHUCKER_SECONDS := 1.8

const PRIZE_START := 3
const PRIZE_CHUCKER := 1
const PRIZE_POCKET := 3
const PRIZE_ATTACKER := 10

const DIGITS := 7
## はずれのうちリーチになる割合。
const REACH_RATE := 0.08
const RUSH_REACH_RATE := 0.1

## 先バレ。通常時に当たる保留のうち先バレする割合と、先バレしたときに当たる割合 (信頼度)。
const FORETELL_HIT_RATE := 0.7
const FORETELL_TRUST := 0.4

const SPIN_SECONDS := 4.5
## 保留がたまっているときの短い変動。
const SHORT_SPIN_SECONDS := 2.4
const REACH_SECONDS := 8.0
const RUSH_SPIN_SECONDS := 0.9
const RUSH_REACH_SECONDS := 3.2
const SETTLE_SECONDS := 0.5
const RUSH_SETTLE_SECONDS := 0.25
const FANFARE_SECONDS := 2.6
const INTERVAL_SECONDS := 0.7
const ENDING_SECONDS := 2.4

var phase := Phase.IDLE
var phase_left := 0.0
var in_rush := false
var rush_spins_left := 0
var holds: Array[Hold] = []
## 図柄 [左, 中, 右]。
var digits: Array[int] = [3, 5, 7]
var is_hit := false
var is_reach := false
## 今の変動が先バレした保留のものか。
var is_foretold := false
## 今の変動が天井によるものか、V ストックを使うものか。
var is_ceiling := false
var is_v_release := false
var spin_seconds := 0.0
var round_number := 0
var round_count := 0
var chucker_left := 0.0

## 前の大当りからの回転数。
var spins_since_hit := 0
## 前の大当りから通常時にはずれた回数。CEILING_SPINS で天井になる。
var ceiling_count := 0
var v_stocks := 0
var total_spins := 0
var total_jackpots := 0
var total_paid := 0
## 初当りから続いている大当りの回数と、その間の出玉。
var chain := 0
var chain_paid := 0

var _rng := RandomNumberGenerator.new()
var _reach_announced := false


## 保留。value は入賞したときに引いた 0 以上 1 未満の乱数で、変動を始めるときに当否を決める。
class Hold:
	var value: float
	var foretold: bool

	func _init(p_value: float, p_foretold := false) -> void:
		value = p_value
		foretold = p_foretold


## はずれる保留が先バレする確率。信頼度が FORETELL_TRUST になる値にする。
static func foretell_miss_rate() -> float:
	var hits := NORMAL_ODDS * FORETELL_HIT_RATE
	return hits * (1.0 - FORETELL_TRUST) / FORETELL_TRUST / (1.0 - NORMAL_ODDS)


static func rush_odds() -> float:
	return 1.0 - pow(1.0 - CONTINUE_RATE, 1.0 / RUSH_SPINS)


func _init(random_seed := -1) -> void:
	if random_seed >= 0:
		_rng.seed = random_seed


func in_bonus() -> bool:
	return phase >= Phase.FANFARE


## 右打ちする場面か。
func aims_right() -> bool:
	return in_rush or in_bonus()


func attacker_open() -> bool:
	return phase == Phase.ROUND


func chucker_open() -> bool:
	return chucker_left > 0.0


## 天井まであと何回はずれるか。0 なら次の変動が必ず当たる。
func spins_to_ceiling() -> int:
	return maxi(CEILING_SPINS - ceiling_count, 0)


func spin_elapsed() -> float:
	return spin_seconds - phase_left if phase == Phase.SPIN else spin_seconds


## 保存する台の状態。玉、保留、変動の途中は含めない。
## 大当り中なら次の RUSH の頭から、RUSH の変動中ならその変動の前から再開する。
func to_save() -> Dictionary:
	var spinning := phase == Phase.SPIN or phase == Phase.SETTLE
	var spins_left := rush_spins_left + 1 if in_rush and spinning else rush_spins_left
	return {
		"in_rush": in_rush or in_bonus(),
		"rush_spins_left": RUSH_SPINS if in_bonus() else spins_left,
		"spins_since_hit": spins_since_hit,
		"ceiling_count": ceiling_count,
		"v_stocks": v_stocks,
		"total_spins": total_spins,
		"total_jackpots": total_jackpots,
		"total_paid": total_paid,
		"chain": chain,
		"chain_paid": chain_paid,
	}


## to_save の値に戻す。ない項目や型が違う項目は今の値のままにする。
func restore(saved: Dictionary) -> void:
	for key: String in to_save():
		if typeof(saved.get(key)) == typeof(get(key)):
			set(key, saved[key])


func enter_start() -> void:
	_pay(PRIZE_START)
	_add_hold()


func enter_chucker() -> void:
	_pay(PRIZE_CHUCKER)
	_add_hold()


func enter_pocket() -> void:
	_pay(PRIZE_POCKET)


func pass_gate() -> void:
	if in_rush and not in_bonus():
		chucker_left = CHUCKER_SECONDS


func enter_attacker() -> void:
	_pay(PRIZE_ATTACKER)
	if phase != Phase.ROUND:
		return
	round_count += 1
	if round_count >= COUNT_PER_ROUND:
		_end_round()


func advance(delta: float) -> void:
	chucker_left = maxf(chucker_left - delta, 0.0)
	if phase == Phase.IDLE:
		_try_spin()
		return
	phase_left -= delta
	if phase == Phase.SPIN and is_reach and not _reach_announced and spin_elapsed() >= reach_time():
		_reach_announced = true
		reach_started.emit()
	if phase_left > 0.0:
		return
	match phase:
		Phase.SPIN:
			_set_phase(Phase.SETTLE, RUSH_SETTLE_SECONDS if in_rush else SETTLE_SECONDS)
			spin_stopped.emit()
		Phase.SETTLE:
			_finish_spin()
		Phase.FANFARE, Phase.INTERVAL:
			_start_round()
		Phase.ROUND:
			_end_round()
		Phase.ENDING:
			_start_rush()


## 図柄が止まる時刻。index は左から数える。
func stop_time(index: int) -> float:
	if index == 1:
		return spin_seconds
	if in_rush:
		return minf(spin_seconds, 1.4) * (0.4 if index == 0 else 0.6)
	return minf(spin_seconds, SPIN_SECONDS) * (0.4 if index == 0 else 0.65)


func reach_time() -> float:
	return stop_time(2)


func _set_phase(next: Phase, seconds: float) -> void:
	phase = next
	phase_left = seconds


func _pay(balls: int) -> void:
	total_paid += balls
	if aims_right():
		chain_paid += balls
	paid.emit(balls)


func _add_hold() -> void:
	if holds.size() >= MAX_HOLDS:
		return
	var value := _rng.randf()
	var hold := Hold.new(value, not aims_right() and _draws_foretell(value))
	holds.append(hold)
	if hold.foretold:
		foretold.emit()


func _draws_foretell(value: float) -> bool:
	return _rng.randf() < (FORETELL_HIT_RATE if value < NORMAL_ODDS else foretell_miss_rate())


func _try_spin() -> void:
	if holds.is_empty():
		return
	var waiting := holds.size()
	var odds := rush_odds() if in_rush else NORMAL_ODDS
	var hold: Hold = holds.pop_front()
	if in_rush:
		rush_spins_left -= 1
	is_hit = hold.value < odds
	is_ceiling = not in_rush and spins_to_ceiling() == 0
	is_v_release = in_rush and not is_hit and rush_spins_left <= 0 and v_stocks > 0
	is_hit = is_hit or is_ceiling or is_v_release
	is_foretold = hold.foretold
	is_reach = is_hit or is_foretold or _rng.randf() < (RUSH_REACH_RATE if in_rush else REACH_RATE)
	_reach_announced = false
	_pick_digits()
	if in_rush:
		spin_seconds = RUSH_REACH_SECONDS if is_reach else RUSH_SPIN_SECONDS
	elif is_reach:
		spin_seconds = REACH_SECONDS
	else:
		spin_seconds = SHORT_SPIN_SECONDS if waiting >= 3 else SPIN_SECONDS
	total_spins += 1
	spins_since_hit += 1
	_set_phase(Phase.SPIN, spin_seconds)
	spin_started.emit()


func _pick_digits() -> void:
	var left := _rng.randi_range(1, DIGITS)
	var middle := left
	var right := left
	if not is_reach:
		right = _other_digit(left)
		middle = _rng.randi_range(1, DIGITS)
	elif not is_hit:
		middle = _other_digit(left)
	digits = [left, middle, right]


func _other_digit(digit: int) -> int:
	return (digit - 1 + _rng.randi_range(1, DIGITS - 1)) % DIGITS + 1


func _finish_spin() -> void:
	if is_hit:
		total_jackpots += 1
		chain = chain + 1 if in_rush else 1
		if not in_rush:
			chain_paid = 0
		spins_since_hit = 0
		ceiling_count = 0
		if is_ceiling:
			v_stocks += CEILING_V_STOCKS
		if is_v_release:
			v_stocks -= 1
		in_rush = false
		round_number = 0
		chucker_left = 0.0
		_set_phase(Phase.FANFARE, FANFARE_SECONDS)
		jackpot_started.emit()
		return
	if not in_rush:
		ceiling_count += 1
	_set_phase(Phase.IDLE, 0.0)
	if in_rush and rush_spins_left <= 0:
		in_rush = false
		chucker_left = 0.0
		rush_ended.emit()


func _start_round() -> void:
	round_number += 1
	round_count = 0
	_set_phase(Phase.ROUND, ROUND_SECONDS)
	round_started.emit()


func _end_round() -> void:
	if round_number >= ROUNDS:
		_set_phase(Phase.ENDING, ENDING_SECONDS)
	else:
		_set_phase(Phase.INTERVAL, INTERVAL_SECONDS)


func _start_rush() -> void:
	in_rush = true
	rush_spins_left = RUSH_SPINS
	_set_phase(Phase.IDLE, 0.0)
	rush_started.emit()

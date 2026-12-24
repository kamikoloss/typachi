extends SceneTree
## 実行: godot --headless --path . -s tests/run_tests.gd

const TypingMatcher := preload("res://scripts/typing_matcher.gd")
const GameSession := preload("res://scripts/game_session.gd")
const PromptDeck := preload("res://scripts/prompt_deck.gd")
const PromptLibrary := preload("res://scripts/prompt_library.gd")
const PachinkoMachine := preload("res://scripts/pachinko_machine.gd")
const RomajiTable := preload("res://scripts/romaji_table.gd")

var _checks := 0
var _failures := 0


func _init() -> void:
	_test_accepted_spellings()
	_test_rejected_spellings()
	_test_guide()
	_test_prompts()
	_test_deck()
	_test_session()
	_test_pachinko_flow()
	_test_pachinko_odds()
	_test_ceiling()
	_test_v_stock()
	_test_foretell()
	print("%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _types(reading: String, keys: String) -> bool:
	var matcher := TypingMatcher.new(reading)
	for key in keys:
		if not matcher.input(key):
			return false
	return matcher.finished


func _test_accepted_spellings() -> void:
	var cases := {
		"し": ["shi", "si", "ci"],
		"しゃ": ["sha", "sya", "shixya", "silya"],
		"じょ": ["jo", "zyo", "jyo", "jixyo"],
		"っち": ["cchi", "tti", "tchi", "xtuti", "ltsuchi"],
		"しゅっしゃ": ["shussha", "syussya", "shuxtusya"],
		"かんい": ["kanni", "kaxni"],
		"かんたん": ["kantann", "kanntann", "kantaxn"],
		"こんにちは": ["konnnichiha", "konnnitiha", "koxnnitiha"],
		"ほんや": ["honnya"],
		"ん。": ["n.", "nn."],
		"AIです。": ["aidesu.", "AIdesu."],
		"ふぁ": ["fa", "fuxa", "hula"],
		"Hi, I'm.": ["hi, i'm.", "Hi, I'm."],
	}
	for reading: String in cases:
		for keys: String in cases[reading]:
			_check(_types(reading, keys), "%s を %s で打てる" % [reading, keys])


func _test_rejected_spellings() -> void:
	var cases := {
		"かんい": "kani", "かんたん": "kantan", "ほんや": "honya",
		"こんにちは": "konnichiha", "し": "su", "かった": "kata",
	}
	for reading: String in cases:
		_check(not _types(reading, cases[reading]), "%s は %s では打てない" % [reading, cases[reading]])
	var matcher := TypingMatcher.new("か")
	matcher.input("k")
	_check(not matcher.input("x") and matcher.remaining() == "a", "ミスで進行状況が変わらない")


func _test_guide() -> void:
	var matcher := TypingMatcher.new("しんぶん")
	_check(matcher.remaining() == "shinbunn", "お手本の初期表示")
	matcher.input("s")
	matcher.input("i")
	_check(matcher.typed == "si" and matcher.remaining() == "nbunn", "打ち方に合わせてお手本が変わる")
	_check(matcher.reading_position() == 1, "かなの進み")
	matcher = TypingMatcher.new("AIです")
	matcher.input("a")
	_check(matcher.typed == "A", "打った文字はお手本の大文字で表示する")


func _test_prompts() -> void:
	var font: Font = load("res://fonts/regular.tres")
	var seen := {}
	for prompt: Dictionary in PromptLibrary.load_all():
		for key: String in ["user", "text"]:
			var id: String = "%s:%s" % [key, prompt[key]]
			_check(not seen.has(id), "お題が重複しない: " + id)
			seen[id] = true
			for character: String in prompt[key]:
				_check(
					font.has_char(character.unicode_at(0)),
					"フォントにない文字「%s」: %s" % [character, prompt[key]]
				)
		var reading: String = prompt["reading"]
		for pos in reading.length():
			_check(
				not RomajiTable.candidates(reading, pos).is_empty(),
				"打てない文字「%s」: %s" % [reading[pos], reading]
			)
		_check(_types(reading, TypingMatcher.new(reading).remaining()), "お手本どおりに打てる: " + reading)


func _test_deck() -> void:
	var all := PromptLibrary.load_all()
	for languages: Array in [["ja", "en"], ["ja"], ["en"]]:
		var deck := PromptDeck.new(all, languages)
		for phase in 20:
			var drawn := deck.draw(9)
			_check(drawn.size() == 9 and not drawn.has(null), "9問配られる")
			var levels := drawn.map(func(prompt: Dictionary) -> int: return int(prompt["level"]))
			_check(levels == [1, 1, 1, 2, 2, 2, 3, 3, 3], "易しい順に並ぶ")
			var used := {}
			for prompt: Dictionary in drawn:
				used[prompt["text"]] = true
				_check(prompt["language"] in languages, "選んだ言語だけが出る")
			_check(used.size() == 9, "フェーズの中で質問が重複しない")

	var prompts := []
	for level in [1, 2, 3]:
		for i in 6:
			prompts.append({"language": "ja", "level": level, "text": "%d-%d" % [level, i]})
	var deck := PromptDeck.new(prompts, ["ja"])
	var seen := {}
	for prompt: Dictionary in deck.draw(9) + deck.draw(9):
		seen[prompt["text"]] = true
	_check(seen.size() == 18, "全部の質問を出し切るまで、同じ質問は出ない")


func _test_session() -> void:
	var prompts := [{"reading": "あ"}, {"reading": "い"}]
	var session := GameSession.new()
	session.start_phase(prompts)
	session.next_prompt()
	session.type_character("x")
	_check(session.suspicion == GameSession.SUSPICION_PER_MISS and session.combo == 0, "ミスで疑惑度が上がる")
	session.type_character("a")
	_check(session.completed_answers == 1 and session.suspicion == 0.0, "答え終えると疑惑度が下がる")
	_check(is_equal_approx(session.accuracy(), 0.5), "正確率")
	session.next_prompt()
	session.advance(999.0)
	_check(session.suspicion == GameSession.SUSPICION_PER_TIMEOUT, "時間切れで疑惑度が上がる")
	_check(not session.next_prompt() and not session.is_over, "質問が尽きても、ゲームは終わらない")

	var score := session.score
	var last := session.seconds_per_key()
	session.start_phase(prompts)
	_check(session.next_prompt() and session.phase == 2 and session.index == 0, "次のフェーズの1問目に進む")
	_check(
		session.suspicion == GameSession.SUSPICION_PER_TIMEOUT and session.score == score and score > 0,
		"疑惑度と得点はフェーズをまたいで続く"
	)
	session.next_prompt()
	_check(session.seconds_per_key() < last, "フェーズが進むと制限時間が短くなる")
	session.phase = 100
	_check(session.seconds_per_key() == GameSession.MIN_SECONDS_PER_KEY, "制限時間には下限がある")

	var exposed := [false]
	session = GameSession.new()
	session.start_phase(prompts)
	session.exposed.connect(func() -> void: exposed[0] = true)
	session.next_prompt()
	for i in 100:
		session.type_character("x")
	_check(session.is_over and exposed[0] and session.missed_keys == 25, "疑惑度が最大でゲームオーバー")


## 右打ち中は必ず入賞するものとして、条件を満たすまで台を進める。
func _run_machine(machine: PachinkoMachine, until: Callable) -> void:
	for i in 10_000_000:
		if until.call():
			return
		if machine.attacker_open():
			machine.enter_attacker()
			machine.advance(0.01)
			continue
		if machine.holds.is_empty() and not machine.in_bonus():
			if machine.in_rush:
				machine.enter_chucker()
			else:
				machine.enter_start()
		machine.advance(10.0)
	_check(false, "台の進行が止まらない")


func _test_pachinko_flow() -> void:
	var machine := PachinkoMachine.new(1)
	for i in 6:
		machine.enter_start()
	_check(machine.holds.size() == PachinkoMachine.MAX_HOLDS, "保留は 4 個まで")
	_check(machine.total_paid == 6 * PachinkoMachine.PRIZE_START, "保留が満タンでも賞球は出る")
	machine.pass_gate()
	_check(not machine.chucker_open(), "通常時は電チューが開かない")

	machine.holds.assign([PachinkoMachine.Hold.new(PachinkoMachine.NORMAL_ODDS)])
	machine.advance(0.01)
	_check(not machine.is_hit, "1/99 を外れた乱数ははずれ")
	_run_machine(machine, func() -> bool: return machine.phase == PachinkoMachine.Phase.IDLE)
	machine.holds.assign([PachinkoMachine.Hold.new(0.0)])
	machine.advance(0.01)
	_check(machine.is_hit and machine.digits.count(machine.digits[0]) == 3, "当たりは図柄がそろう")
	machine.advance(99.0)
	machine.advance(99.0)
	_check(machine.in_bonus() and machine.aims_right(), "大当りで右打ちになる")
	var paid := machine.total_paid
	_run_machine(machine, func() -> bool: return machine.in_rush)
	var full := PachinkoMachine.ROUNDS * PachinkoMachine.COUNT_PER_ROUND * PachinkoMachine.PRIZE_ATTACKER
	_check(machine.total_paid - paid == full, "全ラウンド分の出玉")
	machine.pass_gate()
	_check(machine.chucker_open(), "RUSH 中はスルー通過で電チューが開く")

	for i in PachinkoMachine.RUSH_SPINS:
		_check(machine.in_rush, "RUSH は規定回転まで続く")
		machine.holds.assign([PachinkoMachine.Hold.new(0.999)])
		for step in 3:
			machine.advance(99.0)
	_check(not machine.in_rush and machine.phase == PachinkoMachine.Phase.IDLE, "規定回転はずれると RUSH 終了")


func _test_pachinko_odds() -> void:
	var machine := PachinkoMachine.new(7)
	var normal_spins := 0
	var first_hits := 0
	var continued := 0
	while first_hits < 3000:
		var before := machine.total_spins
		_run_machine(machine, func() -> bool: return machine.in_bonus())
		normal_spins += machine.total_spins - before
		first_hits += 1
		# ここでは素の継続率を見るので、天井でもらう V ストックは使わせない。
		machine.v_stocks = 0
		_run_machine(machine, func() -> bool:
			machine.v_stocks = 0
			return machine.phase == PachinkoMachine.Phase.IDLE and not machine.in_rush)
		continued += machine.chain - 1
	var odds := float(normal_spins) / first_hits
	var rate := float(continued) / (continued + first_hits)
	print("初当り 1/%.1f、継続率 %.1f %%" % [odds, rate * 100.0])
	var expected := (1.0 - pow(98.0 / 99.0, PachinkoMachine.CEILING_SPINS + 1)) * 99.0
	_check(absf(odds - expected) < 6.0, "初当りは天井込みで約 1/%.0f" % expected)
	_check(absf(rate - PachinkoMachine.CONTINUE_RATE) < 0.02, "継続率は約 75%")


## 引く乱数を決めて 1 回転させ、結果が出たところで止める。
func _spin_with(machine: PachinkoMachine, value: float) -> void:
	machine.holds.assign([PachinkoMachine.Hold.new(value)])
	for step in 3:
		machine.advance(99.0)


func _test_ceiling() -> void:
	var machine := PachinkoMachine.new(5)
	for i in PachinkoMachine.CEILING_SPINS:
		_spin_with(machine, 0.999)
	_check(machine.total_jackpots == 0 and machine.spins_to_ceiling() == 0, "297 回転はずれると天井に届く")
	_spin_with(machine, 0.999)
	_check(machine.in_bonus() and machine.is_ceiling, "天井の次の変動は必ず当たる")
	_check(machine.v_stocks == 1, "天井で V ストックが 1 個付く")
	_check(machine.spins_to_ceiling() == PachinkoMachine.CEILING_SPINS, "当たると天井までの回数が戻る")

	machine = PachinkoMachine.new(5)
	_spin_with(machine, 0.0)
	_check(machine.in_bonus() and machine.v_stocks == 0, "ふつうの当たりでは V ストックが付かない")


func _test_v_stock() -> void:
	var machine := PachinkoMachine.new(5)
	machine.v_stocks = 1
	_spin_with(machine, 0.0)
	_run_machine(machine, func() -> bool: return machine.in_rush)
	_spin_with(machine, 0.0)
	_check(machine.chain == 2 and machine.v_stocks == 1, "自力で継続したら V ストックは減らない")
	_run_machine(machine, func() -> bool: return machine.in_rush)
	for i in PachinkoMachine.RUSH_SPINS - 1:
		_spin_with(machine, 0.999)
	_check(machine.in_rush and machine.v_stocks == 1, "最後の変動までは V ストックを使わない")
	_spin_with(machine, 0.999)
	_check(machine.in_bonus() and machine.chain == 3 and machine.v_stocks == 0, "最後の変動で V ストックを使って継続する")
	_run_machine(machine, func() -> bool: return machine.in_rush)
	for i in PachinkoMachine.RUSH_SPINS:
		_spin_with(machine, 0.999)
	_check(not machine.in_rush and not machine.in_bonus(), "V ストックがなければ RUSH が終わる")
	_check(machine.spins_to_ceiling() == PachinkoMachine.CEILING_SPINS, "RUSH の回転は天井に数えない")


func _test_foretell() -> void:
	var machine := PachinkoMachine.new(3)
	var count := [0]
	machine.foretold.connect(func() -> void: count[0] += 1)
	var hits := 0
	var foretold_hits := 0
	for i in 400_000:
		machine.holds.clear()
		machine.enter_start()
		if machine.holds[0].value < PachinkoMachine.NORMAL_ODDS:
			hits += 1
			foretold_hits += int(machine.holds[0].foretold)
	print("先バレ 1/%.1f、信頼度 %.1f %%" % [400_000.0 / count[0], 100.0 * foretold_hits / count[0]])
	_check(absf(float(foretold_hits) / count[0] - PachinkoMachine.FORETELL_TRUST) < 0.03, "先バレの信頼度")
	_check(absf(float(foretold_hits) / hits - PachinkoMachine.FORETELL_HIT_RATE) < 0.03, "当たりのうち先バレする割合")

	machine.holds.assign([PachinkoMachine.Hold.new(0.999, true)])
	machine.advance(0.01)
	_check(machine.is_foretold and machine.is_reach and not machine.is_hit, "先バレしたらはずれでもリーチになる")

	count[0] = 0
	machine.in_rush = true
	for i in 10_000:
		machine.holds.clear()
		machine.enter_chucker()
	_check(count[0] == 0, "RUSH 中は先バレしない")

extends RefCounted
## かな → ローマ字の対応表。
## 各候補は先頭がお手本として表示され、残りも入力として受け付ける。

const VOWELS := "aiueo"
const SOKUON := "っ"
const HATSUON := "ん"

const KANA := {
	"あ": ["a"], "い": ["i", "yi"], "う": ["u", "wu", "whu"], "え": ["e"], "お": ["o"],
	"か": ["ka", "ca"], "き": ["ki"], "く": ["ku", "cu", "qu"], "け": ["ke"], "こ": ["ko", "co"],
	"さ": ["sa"], "し": ["shi", "si", "ci"], "す": ["su"], "せ": ["se", "ce"], "そ": ["so"],
	"た": ["ta"], "ち": ["chi", "ti"], "つ": ["tsu", "tu"], "て": ["te"], "と": ["to"],
	"な": ["na"], "に": ["ni"], "ぬ": ["nu"], "ね": ["ne"], "の": ["no"],
	"は": ["ha"], "ひ": ["hi"], "ふ": ["fu", "hu"], "へ": ["he"], "ほ": ["ho"],
	"ま": ["ma"], "み": ["mi"], "む": ["mu"], "め": ["me"], "も": ["mo"],
	"や": ["ya"], "ゆ": ["yu"], "よ": ["yo"],
	"ら": ["ra"], "り": ["ri"], "る": ["ru"], "れ": ["re"], "ろ": ["ro"],
	"わ": ["wa"], "を": ["wo"],
	"が": ["ga"], "ぎ": ["gi"], "ぐ": ["gu"], "げ": ["ge"], "ご": ["go"],
	"ざ": ["za"], "じ": ["ji", "zi"], "ず": ["zu"], "ぜ": ["ze"], "ぞ": ["zo"],
	"だ": ["da"], "ぢ": ["di"], "づ": ["du"], "で": ["de"], "ど": ["do"],
	"ば": ["ba"], "び": ["bi"], "ぶ": ["bu"], "べ": ["be"], "ぼ": ["bo"],
	"ぱ": ["pa"], "ぴ": ["pi"], "ぷ": ["pu"], "ぺ": ["pe"], "ぽ": ["po"],
	"ぁ": ["xa", "la"], "ぃ": ["xi", "li"], "ぅ": ["xu", "lu"], "ぇ": ["xe", "le"], "ぉ": ["xo", "lo"],
	"ゃ": ["xya", "lya"], "ゅ": ["xyu", "lyu"], "ょ": ["xyo", "lyo"],
	"ゔ": ["vu"],
	"ー": ["-"], "、": [","], "。": ["."], "・": ["/"], "「": ["["], "」": ["]"],
	"！": ["!"], "？": ["?"],
}

const DIGRAPHS := {
	"きゃ": ["kya"], "きゅ": ["kyu"], "きょ": ["kyo"],
	"ぎゃ": ["gya"], "ぎゅ": ["gyu"], "ぎょ": ["gyo"],
	"しゃ": ["sha", "sya"], "しゅ": ["shu", "syu"], "しょ": ["sho", "syo"], "しぇ": ["she", "sye"],
	"じゃ": ["ja", "zya", "jya"], "じゅ": ["ju", "zyu", "jyu"], "じょ": ["jo", "zyo", "jyo"],
	"じぇ": ["je", "zye", "jye"],
	"ちゃ": ["cha", "tya", "cya"], "ちゅ": ["chu", "tyu", "cyu"], "ちょ": ["cho", "tyo", "cyo"],
	"ちぇ": ["che", "tye", "cye"],
	"にゃ": ["nya"], "にゅ": ["nyu"], "にょ": ["nyo"],
	"ひゃ": ["hya"], "ひゅ": ["hyu"], "ひょ": ["hyo"],
	"びゃ": ["bya"], "びゅ": ["byu"], "びょ": ["byo"],
	"ぴゃ": ["pya"], "ぴゅ": ["pyu"], "ぴょ": ["pyo"],
	"みゃ": ["mya"], "みゅ": ["myu"], "みょ": ["myo"],
	"りゃ": ["rya"], "りゅ": ["ryu"], "りょ": ["ryo"],
	"ふぁ": ["fa"], "ふぃ": ["fi"], "ふぇ": ["fe"], "ふぉ": ["fo"],
	"てぃ": ["thi"], "でぃ": ["dhi"], "でゅ": ["dhu"], "とぅ": ["twu"], "どぅ": ["dwu"],
	"うぃ": ["wi"], "うぇ": ["we"], "うぉ": ["who"],
	"ゔぁ": ["va"], "ゔぃ": ["vi"], "ゔぇ": ["ve"], "ゔぉ": ["vo"],
}


## reading の pos 文字目から打てる候補を優先順に返す。
## 返り値の各要素は [ローマ字, 消費するかなの文字数]。
static func candidates(reading: String, pos: int) -> Array:
	var kana := reading[pos]
	var result := []
	if kana == SOKUON:
		result.append_array(_sokuon_candidates(reading, pos))
	elif kana == HATSUON:
		result.append_array(_hatsuon_candidates(reading, pos))
	else:
		result.append_array(_plain_candidates(reading, pos))
	return result


static func _plain_candidates(reading: String, pos: int) -> Array:
	var result := []
	for romaji: String in DIGRAPHS.get(reading.substr(pos, 2), []):
		result.append([romaji, 2])
	var kana := reading[pos]
	if KANA.has(kana):
		for romaji: String in KANA[kana]:
			result.append([romaji, 1])
	elif _is_ascii(kana):
		result.append([kana, 1])
	return result


## 「っ」は次の子音を重ねるか、単独で打つ。
static func _sokuon_candidates(reading: String, pos: int) -> Array:
	var result := []
	if pos + 1 < reading.length() and reading[pos + 1] not in [SOKUON, HATSUON]:
		for next: Array in _plain_candidates(reading, pos + 1):
			var head: String = next[0][0]
			if head < "a" or head > "z" or head == "n" or head in VOWELS:
				continue
			result.append([head + next[0], next[1] + 1])
			if next[0].begins_with("ch"):
				result.append(["t" + next[0], next[1] + 1])
	for romaji: String in ["xtu", "ltu", "xtsu", "ltsu"]:
		result.append([romaji, 1])
	return result


## 「ん」は、次の文字とつながって読まれない場合だけ n 1回で確定できる。
static func _hatsuon_candidates(reading: String, pos: int) -> Array:
	var result := []
	if _single_n_allowed(reading, pos + 1):
		result.append(["n", 1])
	result.append(["nn", 1])
	result.append(["xn", 1])
	return result


static func _single_n_allowed(reading: String, next_pos: int) -> bool:
	if next_pos >= reading.length():
		return false
	if reading[next_pos] == HATSUON:
		return false
	for next: Array in candidates(reading, next_pos):
		var head: String = next[0][0].to_lower()
		if head in VOWELS or head == "n" or head == "y":
			return false
	return true


static func _is_ascii(character: String) -> bool:
	var code := character.unicode_at(0)
	return code >= 0x20 and code < 0x7f

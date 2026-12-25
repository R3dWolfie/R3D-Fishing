class_name SingWords
extends RefCounted
## Reads: which sounds a written word is made of. Most English words by heart or by rule
## (tools/make_words.py), what people write in chats by hand, other alphabets letter by
## letter, and whatever is left gets a syllable of its own, always the same one.

const NAMES := ["AA", "AE", "AH", "AO", "AW", "AY", "B", "CH", "D", "DH", "EH", "ER", "EY", "F", "G", "HH", "IH", "IY", "JH", "K", "L", "M", "N", "NG", "OW", "OY", "P", "R", "S", "SH", "T", "TH", "UH", "UW", "V", "W", "Y", "Z", "ZH"]
const CODES := "aA@owybCdDeEFfghiIjklmnNOJprsStTuUvWYzZ"
const CONTEXTS := [[0, 0], [0, 1], [1, 0], [1, 1], [0, 2], [1, 2], [2, 1], [0, 3], [2, 2], [1, 3], [3, 1], [2, 3], [3, 2], [3, 3], [1, 4], [2, 4], [4, 2]]
const PAD := "#####"
const CHAT := {
	"lol": "L AA L", "lmao": "L AH M AW", "omg": "OW EH M JH IY", "wtf": "W AA T", "brb": "B IY AA R B IY", "gg": "JH IY JH IY", "ok": "OW K EY", "okie": "OW K IY",
	"hai": "HH AY", "hii": "HH AY", "hiya": "HH AY Y AH", "heya": "HH EY Y AH", "uwu": "UW W UW", "owo": "OW W OW", "nya": "N Y AA", "nyaa": "N Y AA AA", "yeet": "Y IY T", "wassup": "W AH S AH P", "sup": "S AH P",
	"hm": "HH AH M", "hmm": "HH AH M", "hmmm": "HH AH M M", "mm": "M AH M", "mhm": "M AH HH AH M", "uhh": "AH AH", "uhm": "AH M", "umm": "AH M", "ahh": "AA AA", "aah": "AA AA", "aww": "AO", "ooh": "UW UW", "oooh": "UW UW", "ohh": "OW OW", "eek": "IY K", "ew": "IY UW",
	"brr": "B ER", "grr": "G ER", "shh": "SH UH", "psst": "P IH S T", "pfft": "P AH F T", "tsk": "T IH S K", "zzz": "Z UH Z", "pls": "P L IY Z", "plz": "P L IY Z", "thx": "TH AE NG K S", "ty": "T EH NG K Y UW", "np": "N OW P R AA B", "idk": "AY D OW N OW",
	"rn": "R AY T N AW", "ngl": "N AA T G AH N AH L AY", "tbh": "T IY B IY EY CH", "xd": "EH K S D IY", "haha": "HH AA HH AA", "hahaha": "HH AA HH AA HH AA", "hehe": "HH EH HH EH", "hihi": "HH IY HH IY", "bruh": "B R AH", "oof": "UW F", "yay": "Y EY", "yus": "Y AH S", "nuh": "N AH", "yea": "Y EH", "yeah": "Y EH", "nah": "N AA", "naw": "N AO",
	"crumpet": "K R AH M P IH T", "butterbelly": "B AH T ER B EH L IY", "coconut": "K OW K AH N AH T", "coconuts": "K OW K AH N AH T S", "gonna": "G AH N AH", "wanna": "W AA N AH", "gotta": "G AA T AH", "ur": "Y AO R", "u": "Y UW", "r": "AA R", "k": "K EY", "i": "AY", "a": "AH", "x": "EH K S",
}
const FACES := {":3": "N Y AA", ":)": "HH EH", ":d": "HH EH HH EH", ":(": "AO", "<3": "M W AA", "^^": "HH IY", "?": "HH AH", "!": "HH EY", "??": "HH AH HH AH", "!!": "HH EY HH EY", "&": "AE N D", "+": "P L AH S", "%": "P ER S EH N T"}
const DIGITS := ["Z IH R OW", "W AH N", "T UW", "TH R IY", "F AO R", "F AY V", "S IH K S", "S EH V AH N", "EY T", "N AY N", "T EH N", "IH L EH V AH N", "T W EH L V", "TH ER T IY N", "F AO R T IY N", "F IH F T IY N", "S IH K S T IY N", "S EH V AH N T IY N", "EY T IY N", "N AY N T IY N"]
const TENS := ["", "", "T W EH N T IY", "TH ER D IY", "F AO R D IY", "F IH F T IY", "S IH K S T IY", "S EH V AH N T IY", "EY T IY", "N AY N T IY"]
## Letters with a hat or a tail, and other alphabets, said in ours.
const FOLD := {
	"à": "a", "á": "a", "â": "a", "ã": "a", "ä": "eh", "å": "o", "æ": "eh", "ā": "a", "ą": "on", "ç": "s", "ć": "ch", "č": "ch", "ď": "d", "è": "e", "é": "ay", "ê": "e", "ë": "e", "ę": "en", "ě": "ye", "ğ": "", "ì": "ee", "í": "ee", "î": "ee", "ï": "ee", "ı": "i",
	"ł": "w", "ñ": "ny", "ń": "ny", "ň": "ny", "ò": "o", "ó": "o", "ô": "o", "õ": "o", "ö": "er", "ø": "er", "œ": "er", "ř": "rzh", "ś": "sh", "š": "sh", "ş": "sh", "ß": "ss", "ť": "t", "ù": "oo", "ú": "oo", "û": "oo", "ü": "oo", "ů": "oo", "ý": "ee", "ÿ": "ee", "ź": "zh", "ż": "zh", "ž": "zh", "þ": "th", "ð": "th",
	"а": "ah", "б": "b", "в": "v", "г": "g", "д": "d", "е": "yeh", "ё": "yo", "ж": "zh", "з": "z", "и": "ee", "й": "y", "к": "k", "л": "l", "м": "m", "н": "n", "о": "oh", "п": "p", "р": "r", "с": "s", "т": "t", "у": "oo", "ф": "f", "х": "h", "ц": "ts", "ч": "ch", "ш": "sh", "щ": "sh", "ъ": "", "ы": "ih", "ь": "", "э": "eh", "ю": "yoo", "я": "yah", "і": "ee", "ї": "yee", "є": "yeh",
	"α": "ah", "β": "v", "γ": "g", "δ": "th", "ε": "eh", "ζ": "z", "η": "ee", "θ": "th", "ι": "ee", "κ": "k", "λ": "l", "μ": "m", "ν": "n", "ξ": "ks", "ο": "oh", "π": "p", "ρ": "r", "σ": "s", "ς": "s", "τ": "t", "υ": "ee", "φ": "f", "χ": "h", "ψ": "ps", "ω": "oh",
}
const HEBREW := {"א": "AA", "ב": "V", "ג": "G", "ד": "D", "ה": "HH", "ו": "OW", "ז": "Z", "ח": "HH", "ט": "T", "י": "IY", "כ": "K", "ך": "HH", "ל": "L", "מ": "M", "ם": "M", "נ": "N", "ן": "N", "ס": "S", "ע": "AA", "פ": "P", "ף": "F", "צ": "T S", "ץ": "T S", "ק": "K", "ר": "R", "ש": "SH", "ת": "T"}
const KANA := {
	"あ": "AA", "い": "IY", "う": "UW", "え": "EH", "お": "OW", "ぁ": "AA", "ぃ": "IY", "ぅ": "UW", "ぇ": "EH", "ぉ": "OW", "か": "K AA", "き": "K IY", "く": "K UW", "け": "K EH", "こ": "K OW", "が": "G AA", "ぎ": "G IY", "ぐ": "G UW", "げ": "G EH", "ご": "G OW",
	"さ": "S AA", "し": "SH IY", "す": "S UW", "せ": "S EH", "そ": "S OW", "ざ": "Z AA", "じ": "JH IY", "ず": "Z UW", "ぜ": "Z EH", "ぞ": "Z OW", "た": "T AA", "ち": "CH IY", "つ": "T S UW", "て": "T EH", "と": "T OW", "だ": "D AA", "ぢ": "JH IY", "づ": "Z UW", "で": "D EH", "ど": "D OW", "っ": "",
	"な": "N AA", "に": "N IY", "ぬ": "N UW", "ね": "N EH", "の": "N OW", "は": "HH AA", "ひ": "HH IY", "ふ": "F UW", "へ": "HH EH", "ほ": "HH OW", "ば": "B AA", "び": "B IY", "ぶ": "B UW", "べ": "B EH", "ぼ": "B OW", "ぱ": "P AA", "ぴ": "P IY", "ぷ": "P UW", "ぺ": "P EH", "ぽ": "P OW",
	"ま": "M AA", "み": "M IY", "む": "M UW", "め": "M EH", "も": "M OW", "や": "Y AA", "ゆ": "Y UW", "よ": "Y OW", "ゃ": "Y AA", "ゅ": "Y UW", "ょ": "Y OW", "ら": "R AA", "り": "R IY", "る": "R UW", "れ": "R EH", "ろ": "R OW", "わ": "W AA", "を": "OW", "ん": "AH N", "ー": "AH",
}

static var _rules := {}
static var _by_heart := PackedByteArray()
static var _lock := Mutex.new()


static func _read() -> void:
	_lock.lock()
	if _rules.is_empty():
		for row: String in FileAccess.get_file_as_string("res://assets/sing/rules.txt").split("\n", false):
			_rules[row.get_slice(" ", 0)] = row.get_slice(" ", 1)
		_by_heart = FileAccess.get_file_as_bytes("res://assets/sing/words.gz").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		if _rules.is_empty():
			_rules["<a>"] = "a"
	_lock.unlock()


## The sounds of one word with everything that hangs on it. Empty for a comma or a dash.
static func sounds(raw: String) -> PackedStringArray:
	_read()
	var word := raw.to_lower()
	if FACES.has(word):
		return FACES[word].split(" ")
	var out := PackedStringArray()
	var bare := ""                     # letters so far
	var number := ""
	for i in word.length() + 1:
		var c := word[i] if i < word.length() else " "
		if c >= "0" and c <= "9":
			out.append_array(_english(bare))
			bare = ""
			number += c
			continue
		if not number.is_empty():
			out.append_array(_number(number))
			number = ""
		if c >= "a" and c <= "z" or c in ["'", "’"]:
			bare += c if c != "’" else "'"
		elif FOLD.has(c):
			bare += FOLD[c]
		else:
			out.append_array(_english(bare))
			bare = ""
			out.append_array(_other(c, out))
	return out


static func _number(digits: String) -> PackedStringArray:
	var out := PackedStringArray()
	if digits.length() > 4 or digits.begins_with("0") and digits.length() > 1:
		for c in digits.left(8):
			out.append_array(DIGITS[c.to_int()].split(" "))
		return out
	var n := digits.to_int()
	if n >= 1000:
		out.append_array(DIGITS[n / 1000].split(" "))
		out.append_array("TH AW Z AH N".split(" "))
		n %= 1000
		if n == 0:
			return out
	if n >= 100:
		out.append_array(DIGITS[n / 100].split(" "))
		out.append_array("HH AH N D R AH D".split(" "))
		n %= 100
		if n == 0:
			return out
	if n >= 20:
		out.append_array(TENS[n / 10].split(" "))
		if n % 10 > 0:
			out.append_array(DIGITS[n % 10].split(" "))
	else:
		out.append_array(DIGITS[n].split(" "))
	return out


static func _english(raw: String) -> PackedStringArray:
	var word := raw.trim_prefix("'").trim_suffix("'")
	if word.is_empty():
		return []
	if CHAT.has(word):
		return CHAT[word].split(" ")
	var known := _heart(word)
	if known.is_empty() and word.contains("'"):
		# "otter's": the word and its ending.
		var end := word.get_slice("'", 1)
		var out := _english(word.get_slice("'", 0))
		out.append_array({"s": ["Z"], "ll": ["AH", "L"], "re": ["ER"], "ve": ["V"], "d": ["D"], "t": ["N", "T"], "m": ["M"]}.get(end, _english(end)))
		return out
	if not known.is_empty():
		return known
	# "sooooo" is a long "so", and gets sung that long.
	var plain := ""
	var held := 0
	for i in word.length():
		if i >= 2 and word[i] == word[i - 1] and word[i] == word[i - 2]:
			held += 1
		else:
			plain += word[i]
	if held > 0:
		var out := _english(plain) if plain != word else PackedStringArray()
		if out.size() > 0 and plain.length() > 1 and plain[-1] == plain[-2]:
			out = _english(plain.left(-1))
		for i in range(out.size() - 1, -1, -1):
			if Sing.is_vowel(out[i]):
				for k in mini(held, 5):
					out.insert(i, out[i])
				break
		return out
	var out := _rule(word)
	for s: String in out:
		if Sing.is_vowel(s):
			return out
	# No vowel in it: spelled when it's short, else with a little breath in the middle.
	if word.length() <= 3:
		out.clear()
		for c in word:
			out.append_array(_letter(c))
	elif not out.is_empty():
		out.insert(out.size() / 2, "AH")
	return out


static func _letter(c: String) -> PackedStringArray:
	return {"a": "EY", "b": "B IY", "c": "S IY", "d": "D IY", "e": "IY", "f": "EH F", "g": "JH IY", "h": "EY CH", "i": "AY", "j": "JH EY", "k": "K EY", "l": "EH L", "m": "EH M", "n": "EH N", "o": "OW", "p": "P IY", "q": "K Y UW", "r": "AA R", "s": "EH S", "t": "T IY", "u": "Y UW", "v": "V IY", "w": "D AH B AH Y UW", "x": "EH K S", "y": "W AY", "z": "Z IY"}.get(c, "AH").split(" ")


static func _rule(word: String) -> PackedStringArray:
	var padded := PAD + word.replace("'", "") + PAD
	var out := PackedStringArray()
	for i in range(5, padded.length() - 5):
		for q in range(CONTEXTS.size() - 1, -1, -1):
			var key := padded.substr(i - CONTEXTS[q][0], CONTEXTS[q][0]) + "<" + padded[i] + ">" + padded.substr(i + 1, CONTEXTS[q][1])
			if _rules.has(key):
				out.append_array(_names(_rules[key]))
				break
	return out


static func _names(code: String) -> PackedStringArray:
	var out := PackedStringArray()
	for c in code:
		out.append(NAMES[CODES.find(c)])
	return out


## Halves the sorted list until the word's line is found.
static func _heart(word: String) -> PackedStringArray:
	var want := (word + " ").to_ascii_buffer()
	var low := 0
	var high := _by_heart.size()
	while low < high:
		var mid := (low + high) / 2
		var from := mid
		while from > low and _by_heart[from - 1] != 10:
			from -= 1
		var to := _by_heart.find(10, mid)
		if to < 0:
			break
		var order := 0
		for i in want.size():
			var c := _by_heart[from + i] if from + i < to else 0
			if c != want[i]:
				order = -1 if c > want[i] else 1
				break
		if order == 0:
			return _names(_by_heart.slice(from + want.size(), to).get_string_from_ascii())
		if order < 0:
			high = from
		else:
			low = to + 1
	return []


static func _other(c: String, before: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var code := c.unicode_at(0)
	if HEBREW.has(c):
		# Vowels aren't written: a little "ah" between two hard ones.
		var mine: PackedStringArray = HEBREW[c].split(" ")
		if not before.is_empty() and not Sing.is_vowel(before[-1]) and not Sing.is_vowel(mine[0]):
			out.append("AA" if code % 3 else "EH")
		out.append_array(mine)
		return out
	if code >= 0x30A1 and code <= 0x30F6:
		c = String.chr(code - 0x60)
	if KANA.has(c):
		return KANA[c].split(" ", false)
	if code < 0x250 or code >= 0x2000 and code < 0x3040 or code >= 0xFE00:
		return out                      # marks and little pictures
	out.append(["K", "M", "N", "S", "T", "R", "Y", "SH", "B", "L"][posmod(code * 7, 10)])
	out.append(["AA", "IY", "UW", "EH", "OW", "AY"][posmod(code / 3, 6)])
	return out

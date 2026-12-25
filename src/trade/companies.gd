class_name Companies
extends RefCounted
## The companies of a world. Whoever hangs up a sign starts one; whoever signs that sign belongs to it, and
## anybody may start another. A company has a name, a label and what it has sent off so far. Everybody in
## the world knows all of them, so that a jar shows its label to everybody.
##
##   code -> {name, dots, version, members {key: name}, sent, orders, earned, day}
##
## A key is what the farm stand uses too: a player's own, without giving anything secret away.

const MOST := 24
const NAME_MOST := 20
const MEMBERS := 16

## What one sees on labels of other people's: Settings, Online, Labels.
enum { NOBODY, OWN, EVERYONE }

static var list := {}


static func reset() -> void:
	list.clear()


static func row(code: String) -> Dictionary:
	return list.get(code, {})


static func of(key: String) -> String:
	for code: String in list:
		if list[code].members.has(key):
			return code
	return ""


static func mine() -> String:
	return of(FarmStand.my_key())


static func title(code: String) -> String:
	return str(row(code).get("name", ""))


## The label as this player wants to see it: bare paper for whoever they'd rather not look at.
static func dots(code: String) -> PackedByteArray:
	var r := row(code)
	if r.is_empty() or not shows(code):
		return GoodsLabel.blank()
	return r.dots


static func shows(code: String) -> bool:
	match int(Settings.now.labels):
		NOBODY: return false
		OWN: return code == mine()
	return true


## Nothing in a name but one line of text, as long as a sign is wide.
static func clean(words: Variant) -> String:
	var out := ""
	for c: String in CafeData.tidy_name(words, NAME_MOST):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	return out.strip_edges()


## "" when a name and a label will do.
static func why_not(name_: Variant, dots_: Variant) -> String:
	if clean(name_).is_empty():
		return "Give your company a name first"
	if not GoodsLabel.fits(dots_):
		return "That label didn't come through. Try again"
	if GoodsLabel.empty(dots_):
		return "Draw something on the label. One stamp will do"
	return ""


static func fresh_code() -> String:
	var code := ""
	while code.is_empty() or list.has(code) or code == "000000":
		code = "%06x" % (randi() & 0xFFFFFF)
	return code


## From a save or from the host: only what belongs in one, or {}.
static func tidy(r: Variant) -> Dictionary:
	if r is not Dictionary or not GoodsLabel.fits(r.get("dots")) or r.get("members") is not Dictionary:
		return {}
	var members := {}
	for key: Variant in r.members:
		if key is String and key.length() <= 64 and members.size() < MEMBERS:
			members[key] = CafeData.tidy_name(r.members[key], 16)
	return {"name": clean(r.get("name")), "dots": r.dots, "version": int(r.get("version", 1)), "members": members, "sent": maxi(0, int(r.get("sent", 0))),
		"earned": maxi(0, int(r.get("earned", 0))), "day": int(r.get("day", 0)), "orders": maxi(0, int(r.get("orders", 0)))}

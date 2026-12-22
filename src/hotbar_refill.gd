class_name HotbarRefill
extends RefCounted
## When the last of something in your paws is used up, its hotbar place takes the nearest
## thing of the same sort from the pack: seeds after seeds, a snack after a snack. A quiet
## line over the hotbar says what came next. Things moved away in a window don't count.

static var line := ""            # waiting for the HUD
static var _said := ""           # the last line shown, kept up a moment
static var _bounce := -1         # the place that just refilled, to hop once on screen


## The place in hand ran out. Called by the player before the hotbar is tidied.
static func ran_out() -> void:
	var gone := Hotbar.now()
	if not Controls.menu_open and not gone.is_empty():
		var next := closest(gone)
		if next:
			Save.hotbar[Save.hot] = next
			line = "Out of %s, %s next" % [Items.name_of(gone).to_lower(), Items.name_of(next).to_lower()]
			_bounce = Save.hot
			Save.touch()
	Hotbar.tidy()


## Which sort of thing refills: seeds, saplings, flowers and food. Not tools or furniture,
## and glow bait is the only bait that sits on the hotbar.
static func sort_of(item: String) -> String:
	var info: Dictionary = Items.LIST.get(item, {})
	if str(info.get("place", "")).begins_with("tree_"):
		return "sapling"
	if info.has("flower"):
		return "flower"
	if info.has("crop") and not info.has("food"):
		return "seed"
	if info.has("food"):
		return "food"
	return ""


## The best stand-in from the pack, or "".
static func closest(gone: String) -> String:
	var sort := sort_of(gone)
	if sort.is_empty():
		return ""
	var best := ""
	var best_score := INF
	for item: String in Save.pack:
		if item == gone or Save.count(item) <= 0 or sort_of(item) != sort or not Hotbar.fits(item) or Save.hotbar.has(item):
			continue
		var score := _distance(gone, item) - Save.count(item) * 0.0001      # a bigger pile breaks a tie
		if score < best_score:
			best_score = score
			best = item
	return best


## How unlike two things of the same sort are: the same dish at other stars is nearest,
## then the same kind of food (raw crop or cooked), the same good effect, then how filling.
static func _distance(a: String, b: String) -> float:
	var x: Dictionary = Items.LIST[a]
	var y: Dictionary = Items.LIST[b]
	var d := 0.0
	if x.has("dish") and y.has("dish") and str(x.dish).trim_suffix(":%s" % x.get("stars", "")) == str(y.dish).trim_suffix(":%s" % y.get("stars", "")):
		return 0.0
	if PackOrder.kind_of(a) != PackOrder.kind_of(b):
		d += 4.0
	if x.get("buff", "") != y.get("buff", ""):
		d += 2.0
	d += absf(float(x.get("food", 0.0)) - float(y.get("food", 0.0))) / 60.0
	var cx: Dictionary = Items.CROPS.get(str(x.get("crop", "")), {})
	var cy: Dictionary = Items.CROPS.get(str(y.get("crop", "")), {})
	if cx.get("liking", "") != cy.get("liking", ""):
		d += 1.0
	return d


## The words over the hotbar: a refill line while it's fresh, else the name of what's out.
static func title(name: String, shown: String, left: float) -> String:
	if line:
		_said = line
		line = ""
		return _said
	if shown == _said and _said and left > 0.9:
		return shown
	return name


static func said(text: String) -> bool:
	return text == _said and not text.is_empty()


## The refilled place on the HUD's hotbar hops once, so the eye finds it.
static func hop(row: Control) -> void:
	if _bounce < 0 or _bounce >= row.get_child_count():
		return
	var place := row.get_child(_bounce) as Control
	_bounce = -1
	place.pivot_offset = place.custom_minimum_size * 0.5
	var t := place.create_tween()
	t.tween_property(place, "scale", Vector2.ONE * 1.22, 0.1).set_trans(Tween.TRANS_SINE)
	t.tween_property(place, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

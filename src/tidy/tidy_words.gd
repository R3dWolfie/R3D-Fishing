class_name TidyWords
extends RefCounted
## What gatherers, signs and lines say about themselves, worked out from what everybody
## already has. Short, and always with the reason when something waits.

const TOOL_WORDS := {"pick": "Digs", "scoop": "Scoops", "snip": "Snips"}


static func lower(item: String) -> String:
	return Items.name_of(item).to_lower()


## "Stone", "Copper ore": what this crab brings from where it stands.
static func brings(tidy: Tidy, p: Base.Piece) -> String:
	var gives: Array = tidy.work_of(p).gives
	var names := PackedStringArray()
	for item: String in gives:
		if not lower(item) in names:
			names.append(lower(item))
	return " and ".join(names)


## How it's doing, for the second line of the prompt.
static func gatherer(tidy: Tidy, p: Base.Piece) -> String:
	var d := p.data
	var full := Tidy.held(d.get("out", {})) >= int(TidyData.BASKET[p.kind])
	var line := chest_ahead(tidy, p)
	if p.kind == TidyData.CRADLE:
		if full:
			return "It's full. " + (line if line else "Nothing gets lost, it just waits")
		var rain := Weather.intensity(Clock.now)
		return ("Rain washes more in" if rain > 0.15 else "Wood and other things sink in") + (". " + line if line else "")
	if full:
		return "Basket full, having a nap. " + (line if line else "A basket line would bring it to a chest")
	var bed := tidy.bed_of(p)
	if bed != null and bed.kind == "duck_house":
		return "Collects the eggs every morning" + (". " + line if line else "")
	if bed != null and Orchard.is_tree(bed.kind):
		return "Picks the fruit as it ripens" + (". " + line if line else "")
	if bed != null and Trees.SECONDS.has(bed.kind):
		return "Snips wood from the tree, which stays" + (". " + line if line else "") if Trees.stage(bed) == 3 else "Waits for the tree to grow"
	if bed != null:
		return "Tends the %s: picks what's ripe and plants it again%s" % [str(Pieces.LIST[bed.kind].name).to_lower(), ". " + line if line else ""]
	var node := tidy.node_of(p)
	var harvest := tidy.base.world.harvest
	if node >= 0 and not harvest.is_there(node):
		return "Waits for the %s to grow back" % str(Harvest.KINDS[harvest.kinds[node]].name).to_lower()
	var tool: String = TOOL_WORDS[TidyData.work_at(harvest, node).tool]
	var text := "%s %s" % [tool, brings(tidy, p)]
	var half := Tidy.held(d.get("out", {})) * 2 >= int(TidyData.BASKET[p.kind])
	match int(d.get("pace", Tidy.Pace.SLOW)):
		Tidy.Pace.SPARKS:
			text += " on sparks, 2× as fast"
		Tidy.Pace.WOUND:
			text += ", wound up"
		_:
			if not half and float(d.get("wound", 0.0)) <= 0.0:
				text += ". Quicker wound up or on sparks"
	if line.is_empty() and half:
		line = "A basket line would bring it to a chest"
	return text + (". " + line if line else "")


## Where its things go along the line, or what they wait for. "" without a line.
static func chest_ahead(tidy: Tidy, p: Base.Piece) -> String:
	tidy.fresh()
	if not tidy._web_of.has(p.id):
		return ""
	var web: Tidy.Web = tidy._web_of[p.id]
	if p.kind == "trap":
		return "Its fish go to the barrel" if not web.barrels.is_empty() else "There's no fish barrel on its line"
	var out: Dictionary = p.data.get("out", {})
	var item := ""
	for one: Variant in out:
		if Tidy.carries(one):
			item = one
			break
	if item.is_empty() and p.kind == TidyData.CRAB:
		item = str((tidy.work_of(p).gives + [""])[0])
	if item.is_empty():
		return "On a line" if web.exact.size() + web.kinds.size() + web.open.size() > 0 else "No chest on its line yet"
	var found := tidy.choose(p.id, item, 1)
	if found[0] != 0:
		return "It goes to the %s" % store_name(tidy.ends[found[0]]).to_lower()
	if found[1] != 0:
		return "The %s is full" % store_name(tidy.ends[found[1]]).to_lower()
	return "No chest on its line wants %s" % lower(item)


## "Plank chest", "Chest for seeds", or just "Chest".
static func store_name(p: Base.Piece) -> String:
	var kind: String = Pieces.LIST[p.kind].name
	var sign := str(p.data.get("wants", ""))
	if sign.begins_with("kind:"):
		return "%s for %s" % [kind, PackOrder.KIND_WORDS[clampi(sign.trim_prefix("kind:").to_int(), 0, PackOrder.KIND_WORDS.size() - 1)]]
	if sign and Items.LIST.has(sign):
		return "%s for %s" % [kind, lower(sign)]
	return kind


## What the next click with this in your paws makes of a chest's sign.
static func next_sign(p: Base.Piece, item: String) -> String:
	var now := str(p.data.get("wants", ""))
	var kind := "kind:%d" % PackOrder.kind_of(item)
	if now == item:
		return kind
	return "" if now == kind else item


static func sign_key(p: Base.Piece, item: String) -> String:
	var next := next_sign(p, item)
	if next.is_empty():
		return "LMB  Take the sign off"
	if next.begins_with("kind:"):
		return "LMB  Sign it for all %s" % PackOrder.kind_words(item)
	return "LMB  Sign it for %s" % lower(item)


## Said once the sign hangs.
static func sign_said(sign: String) -> String:
	if sign.is_empty():
		return "No sign. It takes anything again"
	if sign.begins_with("kind:"):
		return "All %s belong in here now" % PackOrder.KIND_WORDS[sign.trim_prefix("kind:").to_int()]
	return "%s belongs in here now" % Items.name_of(sign)


## A machine with a sign: what it keeps making and what it waits for. "" without one.
static func maker(tidy: Tidy, p: Base.Piece) -> String:
	var item := str(p.data.get("wants", ""))
	var r := Tidy.job_for(p.kind, item) if item else {}
	if r.is_empty():
		return ""
	var why := tidy.why_waits(p, r)
	return "Keeps making %s%s" % [lower(item), ". " + why if why and p.data.get("queue", []).is_empty() else ""]


static func maker_key(p: Base.Piece, item: String) -> String:
	if Tidy.job_for(p.kind, item).is_empty():
		return ""
	return "LMB  Stop making %s" % lower(item) if str(p.data.get("wants", "")) == item else "LMB  Keep making %s" % lower(item)


static func maker_said(item: String, on: bool) -> String:
	return "Keeps making %s from the chests around, up to %d" % [lower(item), TidyData.ENOUGH] if on else "Stops making %s by itself" % lower(item)


## Nothing to put away: why, and what would help.
static func nothing_goes(base: Base, at: Vector3, mine: Dictionary) -> String:
	if mine.is_empty():
		return "Nothing to put away. What's on your hotbar stays with you"
	for p: Base.Piece in base.chests_near(at):
		if p.data.get("wants", ""):
			for item: String in mine:
				if Tidy.wish(p, item) > 0:
					return "The %s is full" % store_name(p).to_lower()
	return "None of this has a home here yet. Look at a chest with a thing in your paws to give it one"


## The lines at the side of the screen after "put away": what went where, what stayed.
static func tell_away(tidy: Tidy, went: Array) -> void:
	var chests := {}
	var all := 0
	for row: Array in went:
		chests.get_or_add(int(row[0]), []).append(row)
		all += int(row[2])
	for id: int in chests:
		var parts := PackedStringArray()
		for row: Array in chests[id].slice(0, 3):
			parts.append("%d %s" % [row[2], lower(row[1])])
		if chests[id].size() > 3:
			parts.append("%d more kinds" % (chests[id].size() - 3))
		var p: Base.Piece = tidy.base.pieces.get(id)
		tidy.said_away.emit("%s: %s" % [store_name(p) if p != null else "Chest", ", ".join(parts)])
	var kept := Tidy.spare().size()
	tidy.base.said.emit("Put away %d thing%s%s" % [all, "" if all == 1 else "s", "" if kept == 0 else ". %d kind%s without a home stay%s with you" % [kept, "" if kept == 1 else "s", "s" if kept == 1 else ""]])

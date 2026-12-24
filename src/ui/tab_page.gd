class_name TabPage
extends RefCounted
## The lower end of the page behind Tab: who's here, and the few things that otherwise have a
## key of their own. So nobody has to know those keys.


static func fill(panels: Panels, col: Control) -> void:
	var world := panels.world
	var me := world.me
	var friends := FriendView.others(world)
	if not friends.is_empty():
		var here := UiKit.row(col, 26)
		FriendView.fill(world, here)
	var foot := UiKit.row(col, 8)
	for more: Array in [["Map", panels.open.bind("map")], ["Fish", panels.open.bind("log")], ["Letters", panels.open.bind("letters")]]:
		_button(foot, more[0], more[1])
	var calls := who_comes(world)
	if calls:
		_button(foot, "Call %s" % calls, func() -> void:
			panels.close()
			me.call_all())
	if not friends.is_empty():
		_button(foot, "Wave", func() -> void:
			panels.close()
			world.together.gestures.ask(Gestures.WAVE))
		if Net.rule("voice") == true and Settings.now.voice_mode > 0:
			var on: bool = Settings.now.voice_mode == 2
			_button(foot, "Mic: %s" % ("on" if on else "with %s" % Controls.key("voice")), func() -> void:
				Settings.put("voice_mode", 1 if on else 2)
				panels._stale = true)


## Whoever comes when you call: a friend from the sea, a hunting pet, or your little submarine.
static func who_comes(world: World) -> String:
	if not Save.companion.is_empty() and world.me.companion != null:
		return "your %s" % Save.companion.kind
	var ship := world.shipyard.company._callable_ship(world.me)
	if ship != null:
		return ship.title
	var out := world.base.animals._sites.values().any(func(p: Base.Piece) -> bool: return not p.data.get("pet_hunt", {}).is_empty())
	return "your pet" if out else ""


static func _button(row: Control, text: String, act: Callable) -> void:
	var b := UiKit.button(text)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 23)
	b.pressed.connect(act)
	row.add_child(b)

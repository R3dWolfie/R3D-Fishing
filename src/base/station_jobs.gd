class_name StationJobs
## A paid job keeps its recipe when the available recipes change.

static var _by_id: Dictionary = {}


static func id_of(recipe: Dictionary) -> String:
	return recipe.get("queue_id", "%s:%s" % [recipe.at, recipe.gives])


static func from_mod(mod_id: String, recipe: Dictionary) -> Dictionary:
	var job := recipe.duplicate()
	if recipe.has("id"):
		job["queue_id"] = "mod:%s:%s" % [mod_id, recipe.id]
	else:
		# A mod can offer several ways of making the same thing.
		job["queue_id"] = "mod:%s:%s:%d:%s" % [mod_id, id_of(recipe), recipe.get("count", 1), JSON.stringify(recipe.get("cost", {}))]
	return job


static func index() -> void:
	_by_id.clear()
	for recipe: Dictionary in Items.RECIPES:
		_by_id[id_of(recipe)] = recipe


static func recipe_for(id: Variant) -> Dictionary:
	return _by_id.get(id, {})


static func load_queue(data: Dictionary, station: String) -> void:
	var queue: Array = data.get("queue", [])
	for i in queue.size():
		var saved: Variant = queue[i]
		var n := -1
		if saved is String:
			if not saved.begins_with("legacy:"):
				continue
			n = int(saved.trim_prefix("legacy:"))
		elif (saved is int or saved is float) and is_finite(saved):
			n = int(saved)
		if n >= 0 and n < Items.RECIPES.size() and Items.RECIPES[n].at == station and Items.RECIPES[n].get("legacy", true):
			queue[i] = id_of(Items.RECIPES[n])
		else:
			# Keep the old index until the active list can name it.
			queue[i] = "legacy:%d" % n

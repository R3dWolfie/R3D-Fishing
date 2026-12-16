extends ModScript
## Runs on the host only. Players don't need to install anything.

var best := {}                   # name -> heaviest catch
var met := {}                    # names we've given a kit


func on_start() -> void:
	var notes := recall()
	best = notes.get("best", {})
	met = notes.get("met", {})


func on_stop() -> void:
	remember({"best": best, "met": met})


func on_join(player: int, who: String) -> void:
	say("Everyone say hi to %s!" % who)
	if not met.has(who):
		met[who] = true
		# They're still loading; give it a moment.
		await get_tree().create_timer(2.0).timeout
		if players().has(player):
			give(player, {"plank": 12, "seed_potato": 2, "daisy": 3})
			tell(player, "A little something to start with. Try /top and /home")


func on_catch(player: int, species: int, weight: float) -> void:
	var who := Net.name_of(player)
	if weight > best.get(who, 0.0):
		best[who] = weight
	var info := FishDB.get_species(species)
	if weight > info.weight.y * 0.9:
		say("%s landed a huge %s!" % [who, info.name])


func on_command(player: int, word: String, _rest: PackedStringArray) -> bool:
	match word:
		"top":
			var names := best.keys()
			names.sort_custom(func(a: String, b: String) -> bool: return best[a] > best[b])
			tell(player, "Heaviest catches: " + ", ".join(names.slice(0, 5).map(func(n: String) -> String: return "%s %.1f kg" % [n, best[n]])) if names else "Nobody caught anything yet")
			return true
		"home":
			move(player, Scenery.SPAWN)
			return true
	return false


func on_build(player: int, kind: String, at: Vector3) -> String:
	# Keep the end of the pier free for fishing.
	if kind != "rail" and at.distance_to(Vector3(0, 1.3, -60)) < 4.0 and not is_admin(player):
		return "The end of the pier is for everyone"
	return ""

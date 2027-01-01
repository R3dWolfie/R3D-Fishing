class_name Orchard
## Fruit trees grown from saplings. They stand on open ground like palms and pines
## (they are in Trees.SECONDS), grow over a few game days, blossom in spring and hang
## with fruit in summer and autumn. Lemons are evergreen and fruit most of the year.
## The host keeps "grown", "season", "fruit" and "shaken" in the piece's data.

const KINDS := ["tree_apple", "tree_cherry", "tree_lemon"]
const FRUIT := {"tree_apple": "apple", "tree_cherry": "cherry", "tree_lemon": "lemon"}
const NAMES := {"tree_apple": "Apple tree", "tree_cherry": "Cherry tree", "tree_lemon": "Lemon tree"}
## Game days from sapling to a full round crown.
const DAYS := {"tree_apple": 2.4, "tree_cherry": 2.0, "tree_lemon": 2.8}
## Most fruit a tree carries before it needs shaking.
const MOST := {"tree_apple": 6, "tree_cherry": 8, "tree_lemon": 5}
const FRUIT_EVERY := 0.09                  # game days for each new fruit in season
const SHAKE_REACH := 3.4                   # from the trunk, along the ground
const CROWN := 1.75                        # middle of a full crown above the ground
## The flowers the bees find on a tree in blossom.
const BLOSSOM := {"tree_apple": "apple_blossom", "tree_cherry": "cherry_blossom", "tree_lemon": "lemon_blossom"}
const ITEMS := {
	"apple": {"name": "Apple", "food": 8, "drink": 4},
	"cherry": {"name": "Cherries", "food": 6, "drink": 3},
	"lemon": {"name": "Lemon", "food": 3, "drink": 8, "about": "Sour on its own, lovely in cooking"},
	"sapling_apple": {"name": "Apple sapling", "place": "tree_apple", "idea": "orchard", "shop": "White blossom, apples in summer and autumn", "about": "Plant it on open ground"},
	"sapling_cherry": {"name": "Cherry sapling", "place": "tree_cherry", "idea": "orchard", "shop": "Pink blossom, cherries in summer and autumn", "about": "Plant it on open ground"},
	"sapling_lemon": {"name": "Lemon sapling", "place": "tree_lemon", "idea": "orchard", "shop": "Evergreen, lemons most of the year", "about": "Plant it on open ground"},
}
const PRICES := {"sapling_apple": 35, "sapling_cherry": 40, "sapling_lemon": 50}
const PIECES := {
	"tree_apple": {"name": "Apple sapling", "slot": "free", "cost": {"sapling_apple": 1}, "size": Vector3(0.6, 0.6, 0.6), "small": true},
	"tree_cherry": {"name": "Cherry sapling", "slot": "free", "cost": {"sapling_cherry": 1}, "size": Vector3(0.6, 0.6, 0.6), "small": true},
	"tree_lemon": {"name": "Lemon sapling", "slot": "free", "cost": {"sapling_lemon": 1}, "size": Vector3(0.6, 0.6, 0.6), "small": true},
}
const IDEAS := {
	"orchard": {"name": "Orchard", "price": 110, "needs": "flowers", "branch": "Garden", "card": Vector2i(3, 1), "pieces": ["tree_apple", "tree_cherry", "tree_lemon"]},
}


static func install(list: Dictionary, prices: Dictionary) -> void:
	list.merge(ITEMS)
	prices.merge(PRICES)


static func is_tree(kind: String) -> bool:
	return kind in KINDS


static func season_at(at: float) -> int:
	return Seasons.of(floori(at / Clock.DAY) + 1) if Clock.DAY > 0.0 else Seasons.SPRING


static func fruits_in(kind: String, season: int) -> bool:
	if kind == "tree_lemon":
		return season != Seasons.WINTER
	return season == Seasons.SUMMER or season == Seasons.AUTUMN


## Apples and cherries drop what's left when winter comes. Lemons hold on.
static func keeps_fruit(kind: String, season: int) -> bool:
	return kind == "tree_lemon" or fruits_in(kind, season)


static func in_blossom(p: Base.Piece) -> bool:
	return Trees.stage(p) == 3 and int(p.data.get("season", -1)) == Seasons.SPRING


static func fruit_on(p: Base.Piece) -> int:
	return int(p.data.get("fruit", 0)) if Trees.stage(p) == 3 else 0


## Host: grows the tree, turns it with the seasons, and ripens fruit in season.
static func advance(p: Base.Piece, seconds: float) -> bool:
	var d := p.data
	var before := [Trees.stage(p), fruit_on(p), int(d.get("season", -1))]
	var grown := float(d.get("grown", 0.0))
	if grown < 1.0:
		d["grown"] = minf(1.0, grown + seconds / (DAYS[p.kind] * Clock.DAY))
	var season := season_at(Clock.now)
	if season != int(d.get("season", -1)):
		d["season"] = season
		if not keeps_fruit(p.kind, season):
			d["fruit"] = 0
	if Trees.stage(p) == 3 and fruits_in(p.kind, season) and int(d.get("fruit", 0)) < MOST[p.kind]:
		var wait := float(d.get("fruit_wait", 0.0)) + seconds / Clock.DAY
		while wait >= FRUIT_EVERY and int(d.get("fruit", 0)) < MOST[p.kind]:
			d["fruit"] = int(d.get("fruit", 0)) + 1
			wait -= FRUIT_EVERY
		d["fruit_wait"] = wait
	return [Trees.stage(p), fruit_on(p), int(d.season)] != before


## Host: everything on the tree comes down into the pack of whoever shook it.
static func shake(base: Base, p: Base.Piece, who: Player, peer: int) -> String:
	if who == null or who.asleep or who.frozen or not who.eye().is_finite():
		return "That won't work"
	var to := who.global_position - p.pos
	if Vector2(to.x, to.z).length() > SHAKE_REACH + (0.3 if not who.local else 0.0) or absf(to.y) > 3.0:
		return "Move closer"
	var frame := Engine.get_physics_frames()
	if frame < int(base.garden_last.get(peer, -100)) + 10:
		return "One thing at a time"
	base.garden_last[peer] = frame
	var n := fruit_on(p)
	if n <= 0:
		return "No fruit to shake down yet"
	var got := {FRUIT[p.kind]: n}
	base.animals.improve(p.pos + Vector3.UP * CROWN, got)       # bees close by set a little more
	if who.local and not Save.room_for(got):
		return "Your pack is full"
	p.data["fruit"] = 0
	p.data["fruit_wait"] = 0.0
	p.data["shaken"] = [Clock.now, n, peer]
	base._tell(p)
	base._give.rpc_id(peer, got)
	base.world.fields.boxes.picked(got)
	base._count_placement(peer, "harvested")
	return ""


## Where the bees find flowers on a tree in blossom.
static func blossom_spots(p: Base.Piece) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not in_blossom(p):
		return out
	for i in 4:
		var a := p.yaw + i * TAU / 4.0 + 0.4
		out.append(p.pos + Vector3(cos(a) * 0.8, CROWN + 0.25 * (i % 2), sin(a) * 0.8))
	return out


## What the tree is up to, in a few words.
static func words(p: Base.Piece) -> String:
	var stage := Trees.stage(p)
	if stage < 3:
		return "%s, %s" % [ITEMS["sapling_" + FRUIT[p.kind]].name, Trees.YOUNG[stage]]
	var season := int(p.data.get("season", season_at(Clock.now)))
	var n := fruit_on(p)
	if n > 0:
		var fruit: String = FRUIT[p.kind]
		return "%s, %d %s" % [NAMES[p.kind], n, fruit + ("" if n == 1 else "s") if fruit != "cherry" else ("cherry" if n == 1 else "cherries")]
	if season == Seasons.SPRING:
		return "%s in blossom" % NAMES[p.kind]
	if fruits_in(p.kind, season):
		return "%s, fruit is coming" % NAMES[p.kind]
	return "%s, resting for winter" % NAMES[p.kind]

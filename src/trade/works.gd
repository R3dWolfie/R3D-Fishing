class_name Works
extends RefCounted
## The common face of everything one puts things into and takes things out of. Whoever brings or
## fetches (paws, a basket line) asks here and doesn't need to know what it is:
##
##   Works.has(p)                   does this piece have the face at all?
##   Works.accepts(p, "tomato")     how many of these it would take right now, 0 for none
##   Works.put(p, "tomato", 3)      puts them in and says how many went in (host)
##   Works.out(p)                   what's finished and may go: {item: how many}. Only to read
##   Works.take(p, item, n)         takes that out and says how many there were (host)
##
## Whoever puts or takes tells the others afterwards, once: base._tell(p).
## What paws do in between (stirring, stamping, the label) isn't here on purpose: no line and no
## toy can do it.
##
## A new kind joins with one line before a world opens, like the hooks of basket lines do:
##   Works.join("hen_house", HenFace.new())


## What a kind of piece says about itself. Override what fits; as it stands nothing goes in, and
## whatever lies in the piece's `out`, where crabs and machines put theirs, may be taken.
class Face extends RefCounted:
	func accepts(_p: Base.Piece, _item: String) -> int:
		return 0

	func put(_p: Base.Piece, _item: String, _n: int) -> int:
		return 0

	func out(p: Base.Piece) -> Dictionary:
		return p.data.get("out", {})

	func take(p: Base.Piece, item: String, n: int) -> int:
		var there: Dictionary = p.data.get("out", {})
		var got := clampi(n, 0, int(there.get(item, 0)))
		if got > 0:
			there[item] = int(there[item]) - got
			if there[item] <= 0:
				there.erase(item)
		return got


static var _faces := {}            # kind -> Face


static func join(kind: String, face: Face) -> void:
	_faces[kind] = face


static func kinds() -> Array:
	return _faces.keys()


static func has(p: Base.Piece) -> bool:
	return p != null and _faces.has(p.kind)


static func accepts(p: Base.Piece, item: String) -> int:
	return maxi(0, (_faces[p.kind] as Face).accepts(p, item)) if has(p) else 0


static func put(p: Base.Piece, item: String, n: int) -> int:
	n = mini(n, accepts(p, item))
	return (_faces[p.kind] as Face).put(p, item, n) if n > 0 else 0


static func out(p: Base.Piece) -> Dictionary:
	return (_faces[p.kind] as Face).out(p) if has(p) else {}


static func take(p: Base.Piece, item: String, n: int) -> int:
	return (_faces[p.kind] as Face).take(p, item, n) if n > 0 and has(p) else 0

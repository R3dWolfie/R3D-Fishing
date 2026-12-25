class_name MillFace
extends Works.Face
## The two flour mills: a basket line may bring wheat and take the flour. Turning the stone stays
## what it was, a job for paws or sparks.


func accepts(p: Base.Piece, item: String) -> int:
	return SparkMill.hopper(p) - int(BakeRules.mill(p).get("wheat", 0)) if item == "wheat" else 0


func put(p: Base.Piece, _item: String, n: int) -> int:
	var m: Dictionary = p.data.get_or_add("mill", {})
	m["wheat"] = int(m.get("wheat", 0)) + n
	return n


func out(p: Base.Piece) -> Dictionary:
	var n := int(BakeRules.mill(p).get("flour", 0))
	return {Baking.FLOUR: n} if n > 0 else {}


func take(p: Base.Piece, item: String, n: int) -> int:
	if item != Baking.FLOUR:
		return 0
	var got := clampi(n, 0, int(BakeRules.mill(p).get("flour", 0)))
	if got > 0:
		p.data.mill["flour"] = int(p.data.mill.flour) - got
	return got

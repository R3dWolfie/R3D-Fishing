class_name GiveCoins
## Money for a friend: a row of sums in the window, and the pouch that's held out.

const SUMS := [10, 50, 200, 1000]

static var _pouch: ArrayMesh


static func row(panel: Panels, col: Control) -> void:
	var line := UiKit.row(col, 6)
	line.add_child(UiKit.label("Money", 22, UiKit.INK, false))
	var sums := SUMS.filter(func(n: int) -> bool: return n < Save.money)
	sums.append(Save.money)
	for n: int in sums:
		var b := UiKit.button("$%d" % n if n != Save.money else "All, $%d" % n, UiKit.SEA)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			panel.close()
			panel.world.together.hand_over.offer(panel.world.me, HandOver.COINS, n))
		line.add_child(b)


## A little bag tied at the neck, with a coin looking out.
static func pouch() -> ArrayMesh:
	if _pouch == null:
		var k := MeshKit.new()
		var cloth := Color("b8743f")
		k.blob(Vector3(0, 0.0, 0), Vector3(0.17, 0.15, 0.16), cloth, 10, 18)
		k.blob(Vector3(0, -0.07, 0), Vector3(0.18, 0.09, 0.17), cloth.darkened(0.06), 8, 18)
		k.blob(Vector3(0, 0.19, 0), Vector3(0.11, 0.045, 0.10), cloth.lightened(0.1), 7, 16)
		k.rod(Vector3(0, 0.125, 0), Vector3(0, 0.155, 0), 0.078, 0.078, 14, Color("ffd166"))
		k.rod(Vector3(0.03, 0.24, 0.022), Vector3(0.03, 0.24, -0.002), 0.07, 0.07, 18, Color("f2b632"))
		_pouch = k.commit()
	return _pouch

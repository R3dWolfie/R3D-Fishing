class_name Pixels
extends RefCounted
## Paints on the small screens of the cabinets: letters of three by six dots and little figures that
## are written down as rows of letters, each letter a colour.

const INK := {".": Color(0, 0, 0, 0), "k": Color("2b2238"), "w": Color("fff4dc"), "r": Color("e8604f"), "o": Color("f39a4a"), "y": Color("f8d25c"), "g": Color("6fc27a"),
	"t": Color("4fb0a8"), "b": Color("4a86c8"), "n": Color("7a5140"), "s": Color("e6bf7f"), "p": Color("f29ac0"), "v": Color("a98bdc"), "c": Color("a6e6e0"), "d": Color("c04a48"), "l": Color("c99a5c")}

const FONT := {
	"A": "757755", "B": "655656", "C": "344443", "D": "655556", "E": "746447", "F": "746444", "G": "344553", "H": "557555", "I": "722227", "J": "111152", "K": "556655", "L": "444447",
	"M": "577555", "N": "655555", "O": "255552", "P": "655644", "Q": "255563", "R": "655655", "S": "342116", "T": "722222", "U": "555557", "V": "555552", "W": "555775", "X": "552255", "Y": "552222", "Z": "712247",
	"0": "755557", "1": "262227", "2": "612447", "3": "612116", "4": "557111", "5": "746116", "6": "344757", "7": "711222", "8": "757557", "9": "757116",
	".": "000002", "-": "000700", "?": "612202", "+": "002720", ":": "020020", "'": "220000", ",": "000024", "/": "112244", "&": "252557",
}
const TALL := 6

static var _figures := {}


## The same letters without what a small screen can't show.
static func plain(words: String) -> String:
	var out := ""
	for i in words.length():
		var c := words.substr(i, 1).to_upper()
		out += c if FONT.has(c) or c == " " else ""
	return out.strip_edges()


static func wide(words: String) -> int:
	return maxi(0, words.length() * 4 - 1)


static func write(img: Image, words: String, x: int, y: int, col: Color, big := 1) -> void:
	for i in words.length():
		var rows: String = FONT.get(words.substr(i, 1), "")
		for r in rows.length():
			var bits := rows.unicode_at(r) - 48
			for c in 3:
				if bits & (4 >> c):
					img.fill_rect(Rect2i(x + (i * 4 + c) * big, y + r * big, big, big), col)


static func middle(img: Image, words: String, y: int, col: Color, big := 1) -> void:
	write(img, words, (img.get_width() - wide(words) * big) / 2, y, col, big)


## A figure as a small picture, drawn once. `swap` changes a colour: {"r": "b"}.
static func figure(rows: Array, flip := false, swap := {}) -> Image:
	var key := hash([rows, flip, swap])
	if _figures.has(key):
		return _figures[key]
	var img := Image.create_empty((rows[0] as String).length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in (rows[y] as String).length():
			var c: String = rows[y][x]
			img.set_pixel(img.get_width() - 1 - x if flip else x, y, INK[swap.get(c, c)])
	_figures[key] = img
	return img


static func put(img: Image, what: Image, x: int, y: int) -> void:
	img.blend_rect(what, Rect2i(Vector2i.ZERO, what.get_size()), Vector2i(x, y))

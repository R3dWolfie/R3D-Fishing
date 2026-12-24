class_name SaunaWords
## What a barrel says when you look at it, and what the ones who live here say inside it.

const HEAT := ["cold", "a bit warm", "warm", "hot"]
const IN := ["Budge up. No, the other way.", "Mind the stove. I sat on it once.", "I can't see my own feet. Are they there?", "Who took the stripy towel?", "My nose is running. It's running out of the door.",
	"It was hotter on Tuesday. Did you open the door?", "I left a sausage on the stones. Don't tell anybody.", "Is that your knee or mine?"]
const STEAM := ["Ooh. More.", "That's my eyebrows gone.", "Who poured that? Do it again.", "It's spitting. Is it meant to spit?"]
const OUT := ["Right. I'm going in the sea. Hold my towel.", "That's enough. My ears are hot.", "I'm off. Have you seen my other shoe?"]


static func heat_word(heat: float) -> String:
	return HEAT[0 if heat < 0.12 else (1 if heat < 0.35 else (2 if heat < 0.68 else 3))]


## The first line: what it is and how it's doing.
static func state(p: Base.Piece) -> String:
	var heat := Sauna.heat(p.data)
	var left := Sauna.burns_for(p.data)
	var word := heat_word(heat)
	if Sauna.steam(p.data) > 0.25:
		word += " and full of steam"
	if left <= 0.0:
		return "Barrel sauna, %s, no fire" % word
	return "Barrel sauna, %s, wood for %s" % [word, minutes(left)]


static func minutes(seconds: float) -> String:
	return "%d s" % (ceili(seconds / 10.0) * 10) if seconds < 55.0 else "%d min" % roundi(seconds / 60.0)

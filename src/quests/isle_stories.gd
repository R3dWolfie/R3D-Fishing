class_name IsleStories
## Stable IDs travel with the player. Keep old step IDs when editing a story.

const PEOPLE := [
	{"id": "purl", "isle": "Threadwind", "name": "Purl", "animal": "sheep", "voice": 1, "fur": 5,
		"wear": {"hat": ["straw_hat", 35], "top": ["overalls", 30], "neck": ["bandana", 17]},
		"color": Color("db9b51"), "likes": ["fibre", "sailgrass", "daisy", "rope"], "crop": "sailgrass",
		"mail": {"seed_flax": 3}, "clothes": "purl_cap", "piece": "purl_chime", "fish": "seam_fin",
		"visit": "You've done a lot with this place. Mine started with a plank I couldn't carry back."},
	{"id": "marm", "isle": "Kettle Bank", "name": "Marm", "animal": "dog", "voice": -2, "fur": 0,
		"wear": {"hat": ["beanie", 11], "top": ["cafe_apron", 17], "feet": ["slippers", 5]},
		"color": Color("cf735a"), "likes": ["stone", "kettle_mint", "potato", "poppy"], "crop": "kettle_mint",
		"mail": {"seed_kettle_mint": 3}, "clothes": "marm_apron", "piece": "marm_kettle", "fish": "brickback",
		"visit": "Good walls. I judge a place by where I could put a kettle."},
	{"id": "wicket", "isle": "Wickwater", "name": "Wicket", "animal": "otter", "voice": 0, "fur": 21,
		"wear": {"hat": ["lantern_hat", 32], "top": ["sailor_top", 13], "neck": ["shell_necklace", 35]},
		"color": Color("49b4a6"), "likes": ["wick_pearl", "glass", "bluebell", "fibre"], "crop": "wick_pearl",
		"mail": {"seed_flax": 3}, "clothes": "wick_hood", "piece": "wick_globe", "fish": "wickflash",
		"visit": "I could see your place from the water. It's nice knowing whose light that is."},
	{"id": "moth", "isle": "Velvet Brim", "name": "Moth", "animal": "rabbit", "voice": -1, "fur": 16,
		"wear": {"hat": ["witch_hat", 26], "top": ["short_sweater", 25], "back": ["moth_wings", 35]},
		"color": Color("b982bf"), "likes": ["velvet_cap", "lavender", "wood", "glowcap"], "crop": "velvet_cap",
		"mail": {"seed_velvet_cap": 3}, "clothes": "moth_cape", "piece": "moth_seat", "fish": "velvet_dace",
		"visit": "Nice place to stay up past your bedtime. I can tell these things."},
	{"id": "tuck", "isle": "Bobbin Hill", "name": "Tuck", "animal": "fox", "voice": 2, "fur": 20,
		"wear": {"hat": ["beret", 30], "top": ["flannel", 3], "back": ["backpack", 12]},
		"color": Color("7bb56c"), "likes": ["bobbin_nut", "wood", "sunflower", "coconut"], "crop": "bobbin_nut",
		"mail": {"seed_potato": 3}, "clothes": "tuck_beret", "piece": "tuck_bench", "fish": "acorn_skate",
		"visit": "I brought a pencil to take measurements. Then I remembered this is your house."},
]

const VISIT_REMARKS := [
	{"kind": "floor", "line": "You put a floor where I would have put another peg. Much nicer on the feet."},
	{"kind": "campfire", "line": "That's a good hearth. I can see where I'd put my kettle."},
	{"kind": "lamp", "line": "I found your lamp before I found the door. That's the right way round."},
	{"kind": "stool", "line": "That stool looks like a sensible place to sit well past dark."},
	{"kind": "planter", "line": "You left room at both ends of the planter. I measured with my eyes."},
]

const STORIES := [
	{"id": "purl_wind", "who": "purl", "name": "The wind's day off", "rewards": {"hearts": 2, "money": 20}, "steps": [
		{"id": "arrive", "kind": "talk", "line": "The mill sings on still days. On windy days it sounds like my aunt getting out of a chair.", "answer": "Can we fix it?"},
		{"id": "soften", "kind": "bring", "item": "fibre", "count": 3, "label": "Bring 3 fibre to Purl", "line": "Three tufts of fibre would pad the axle. The sound is getting into my knitting.", "answer": "Here is the fibre"},
		{"id": "sight", "kind": "find", "mark": "ribbon", "label": "Read the ribbon on the far wind post", "line": "Look at the ribbon on the post across the mill path. Tell me which way it's been pointing."},
		{"id": "sit", "kind": "build", "piece": "stool", "label": "Build a stool in Purl's marked patch", "line": "It was my chair making that noise. Set a stool in the marked patch. I will sit with considerably more dignity.", "answer": "Try the stool"},
		{"id": "listen", "kind": "talk", "label": "Talk to Purl by the mill", "line": "My aunt built this mill. I was afraid a quiet mill would feel like forgetting her. Turns out the wind has quite a bit to say.", "answer": "Let's listen"},
	]},
	{"id": "marm_tea", "who": "marm", "name": "Tea for two", "rewards": {"hearts": 2, "money": 20}, "steps": [
		{"id": "arrive", "kind": "talk", "line": "The spring does most of the cooking here. My job is standing close enough to be thanked.", "answer": "What are you making?"},
		{"id": "mint", "kind": "bring", "item": "kettle_mint", "count": 2, "label": "Pick 2 mint by the spring and bring it to Marm", "line": "Pick two Kettle mint from the spring bank. I'm trying an old recipe that just says 'enough'.", "answer": "Here is the mint"},
		{"id": "cup", "kind": "find", "mark": "cup", "label": "Look for the cup above the spring", "line": "There should be another cup on the stones above the spring. Look underneath it for a name."},
		{"id": "table", "kind": "build", "piece": "table", "label": "Build a table in Marm's marked patch", "line": "That was my brother's cup. Let's put a proper table in the marked patch, with room for two.", "answer": "The table is ready"},
		{"id": "steam", "kind": "talk", "line": "We used to leave the best cup for visitors. My brother always used it when he got home. I've decided he was right.", "answer": "Save me a cup"},
	]},
	{"id": "wicket_light", "who": "wicket", "name": "A light below", "rewards": {"hearts": 2, "money": 25}, "steps": [
		{"id": "arrive", "kind": "talk", "line": "People think I keep the lamps for ships. Mostly I want to know where I left my shoes.", "answer": "What lights the lagoon?"},
		{"id": "glass", "kind": "bring", "item": "wood", "count": 3, "label": "Bring 3 wood to Wicket", "line": "Three bits of wood would make new frames. I keep trying to mend the old ones with optimism.", "answer": "Here is the wood"},
		{"id": "glint", "kind": "photo", "fish": "wickflash", "label": "Photograph a Wickflash under the lagoon", "line": "Look under the lagoon for a Wickflash. Get close, center the fish and take a picture. I want to borrow that colour."},
		{"id": "lamp", "kind": "build", "piece": "lamp", "label": "Build a lamp in Wicket's marked patch", "line": "That blue is just right. Put a lamp in the marked patch so we can see what a light looks like from both sides of the water.", "answer": "The lamp is standing"},
		{"id": "home", "kind": "talk", "line": "My mother kept a light for me when I couldn't get home before dark. Next time I go out, will you leave this one on?", "answer": "I'll leave it lit"},
	]},
	{"id": "moth_hat", "who": "moth", "name": "The travelling hat", "rewards": {"hearts": 2, "money": 20}, "steps": [
		{"id": "arrive", "kind": "talk", "line": "I had a hat. It had less sense than a hat ought to have, even allowing for the absence of a head.", "answer": "Where did it go?"},
		{"id": "print", "kind": "find", "mark": "tag", "label": "Read the fabric caught on the big mushroom", "line": "First look for purple cloth on the big mushroom. The wind was running downhill that morning."},
		{"id": "wreck", "kind": "find", "mark": "hat", "label": "Find Moth's hat in the wreck by the west beach", "line": "Purple wool. Of course. Follow the west beach out to my old skiff. Look in the bow, below the water."},
		{"id": "cap", "kind": "bring", "item": "velvet_cap", "count": 2, "label": "Bring 2 Velvet caps to Moth", "line": "The brim has had a hard week. Bring two Velvet caps and I'll use the colour to patch it.", "answer": "Here are the caps"},
		{"id": "fire", "kind": "build", "piece": "campfire", "label": "Build a campfire in Moth's marked patch", "line": "Build a campfire in the marked patch. It can dry while we sit there and say nothing about it.", "answer": "It's ready to light"},
		{"id": "home", "kind": "talk", "line": "It was my first hat. First thing I ever made that fit me. Funny how long it can take to get the hang of your own head.", "answer": "It suits you"},
	]},
	{"id": "tuck_tree", "who": "tuck", "name": "Room at the roots", "rewards": {"hearts": 2, "money": 20}, "steps": [
		{"id": "arrive", "kind": "talk", "line": "I built a tree house. The tree is taking full credit.", "answer": "What's next?"},
		{"id": "nuts", "kind": "bring", "item": "bobbin_nut", "count": 2, "label": "Bring 2 Bobbin nuts to Tuck", "line": "I want to plant two Bobbin nuts. The best ones are on the sunny side of the hill.", "answer": "I found two nuts"},
		{"id": "measure", "kind": "find", "mark": "measure", "label": "Read the height marks on the old trunk", "line": "There are marks on the tree behind the hut. The lowest line is easy to miss. Give it a look."},
		{"id": "room", "kind": "build", "piece": "planter", "label": "Build a planter in Tuck's marked patch", "line": "That lowest line was me. A planter in the marked patch would give the next tree a gentler start than we got.", "answer": "The planter is ready"},
		{"id": "years", "kind": "talk", "line": "We'll plant them. One for a tree house and one for the pleasure of leaving a tree alone.", "answer": "I'll come back to see"},
	]},
]

const WISHES := [
	["fibre", "wood", "stone", "daisy", "rope", "sailgrass"],
	["stone", "wood", "fibre", "kettle_mint", "potato", "poppy"],
	["wick_pearl", "stone", "fibre", "wood", "bluebell", "glass"],
	["velvet_cap", "wood", "fibre", "stone", "lavender", "glowcap"],
	["bobbin_nut", "wood", "stone", "fibre", "sunflower", "coconut", "sea_boot"],
]

const WISH_LINES := [
	"I keep a list of small jobs, so I can put off the big ones. Could you spare %s?",
	"There's room on my kitchen shelf for %s. I'm sure the cups won't mind.",
	"Could you bring %s? I'll keep the low lamp on for you.",
	"I could use %s. I have put aside a perfectly good corner for it.",
	"If you find %s, I'd put it to work. I've measured the shelf twice.",
]

const LETTERS := [
	["There are seeds in the fold. That is why my handwriting goes uphill.", "The chime is meant to sound a little uncertain. I like that in a chime.", "I made the brim wide enough for two ears and most of an opinion.", "Seamfins turn up where the far bank drops away. Leave your hook shallow.", "I left the mill in charge of itself for a day. I hope to come by your place."],
	["These seeds came out of an old tin. The stencilling says screws.", "Here is how I make a low kettle stand. The first sketch caught fire.", "You can wipe your hands on this apron. It looks better when you do.", "Brickbacks like the warm side of the bank, away from the boat landing.", "I should like to see what you've made. I'll bring my own cup."],
	["Try these seeds. Mine refused to bloom until I stopped checking on them.", "I drew you a globe lamp. I had to draw the dark around it to get it right.", "Here's a hood I can spot on a moonless night. I hope that comes in handy.", "I marked a patch off the outer point. The Wickflash is easier to hook there.", "I'll walk over the next time the tide allows. I have never learned to pack light."],
	["Plant these in a quiet corner. They only look delicate.", "A low seat for long evenings. I no longer design for quick departures.", "I made you a cape. The pockets are on the inside where secrets go.", "Look for Velvet dace in the water behind the caps. Drop the hook gently.", "I'll come by when I can. Please don't tidy for me. I would only be suspicious."],
	["Seeds enclosed. I have learned to label the envelope and also the seeds.", "Here's the curved bench. I got the idea by trying to sit on a branch.", "A spare beret for good thinking. It also works for bad thinking.", "There's a sandy dip off my hill. That's where the Acorn skates turn.", "I drew a little map to your place. If I arrive with it upside down, say nothing."],
]

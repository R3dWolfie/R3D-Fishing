class_name IsleStories
## Stable IDs travel with the player. Keep old step IDs when editing a story.

const PEOPLE := [
	{"id": "purl", "isle": "Threadwind", "name": "Purl", "animal": "sheep", "voice": 1, "fur": 5,
		"wear": {"hat": ["straw_hat", 35], "top": ["overalls", 30], "neck": ["bandana", 17]},
		"color": Color("db9b51"), "likes": ["fibre", "sailgrass", "daisy", "rope"], "crop": "sailgrass",
		"mail": {"seed_flax": 3}, "clothes": "purl_cap", "piece": "purl_chime", "fish": "seam_fin",
		"visit": "You've done a lot here. What did the planks cost? I'd have got them cheaper."},
	{"id": "marm", "isle": "Kettle Bank", "name": "Marm", "animal": "dog", "voice": -2, "fur": 0,
		"wear": {"hat": ["beanie", 11], "top": ["cafe_apron", 17], "feet": ["slippers", 5]},
		"color": Color("cf735a"), "likes": ["stone", "kettle_mint", "potato", "poppy"], "crop": "kettle_mint",
		"mail": {"seed_kettle_mint": 3}, "clothes": "marm_apron", "piece": "marm_kettle", "fish": "brickback",
		"visit": "Good walls. Where do you keep the food? Is that all of it?"},
	{"id": "wicket", "isle": "Wickwater", "name": "Wicket", "animal": "otter", "voice": 0, "fur": 21,
		"wear": {"hat": ["lantern_hat", 32], "top": ["sailor_top", 13], "neck": ["shell_necklace", 35]},
		"color": Color("49b4a6"), "likes": ["wick_pearl", "glass", "bluebell", "fibre"], "crop": "wick_pearl",
		"mail": {"seed_flax": 3}, "clothes": "wick_hood", "piece": "wick_globe", "fish": "wickflash",
		"visit": "I saw your light and rowed at it. I hit the pier. Sorry about the pier."},
	{"id": "moth", "isle": "Velvet Brim", "name": "Moth", "animal": "rabbit", "voice": -1, "fur": 16,
		"wear": {"hat": ["witch_hat", 26], "top": ["short_sweater", 25], "back": ["moth_wings", 35]},
		"color": Color("b982bf"), "likes": ["velvet_cap", "lavender", "wood", "glowcap"], "crop": "velvet_cap",
		"mail": {"seed_velvet_cap": 3}, "clothes": "moth_cape", "piece": "moth_seat", "fish": "velvet_dace",
		"visit": "I can see your house from my window. It's bigger than I wrote down."},
	{"id": "tuck", "isle": "Bobbin Hill", "name": "Tuck", "animal": "fox", "voice": 2, "fur": 20,
		"wear": {"hat": ["beret", 30], "top": ["flannel", 3], "back": ["backpack", 12]},
		"color": Color("7bb56c"), "likes": ["bobbin_nut", "wood", "sunflower", "coconut"], "crop": "bobbin_nut",
		"mail": {"seed_potato": 3}, "clothes": "tuck_beret", "piece": "tuck_bench", "fish": "acorn_skate",
		"visit": "I brought a ruler. Can you hold this end? It won't take long."},
]

const VISIT_REMARKS := [
	{"kind": "floor", "line": "That's a real floor. Mine's a carpet, and then it's grass."},
	{"kind": "campfire", "line": "Good fire. You could get a pot on that. I've got one in the boat."},
	{"kind": "lamp", "line": "That's a good lamp. Can I take the glass off and look inside?"},
	{"kind": "stool", "line": "May I sit here? Thank you. I'll be off at about two."},
	{"kind": "planter", "line": "That planter's level. I checked it while you were looking at the sea."},
]

const STORIES := [
	{"id": "purl_wind", "who": "purl", "name": "The wind's day off", "rewards": {"hearts": 2, "money": 20}, "steps": [
		{"id": "arrive", "kind": "talk", "line": "Do you hear that squeaking? I haven't slept since Sunday. It's the mill.", "answer": "Can we fix it?"},
		{"id": "soften", "kind": "bring", "item": "fibre", "count": 3, "label": "Bring 3 fibre to Purl", "line": "The axle needs stuffing. Three bits of fibre will do. I've got my own, but I'm selling that.", "answer": "Here is the fibre"},
		{"id": "sight", "kind": "find", "mark": "ribbon", "label": "Read the ribbon on the far wind post", "line": "It still squeaks. I'll have to turn the whole mill. Which way does the ribbon point, on the post across the path?"},
		{"id": "sit", "kind": "build", "piece": "stool", "label": "Build a stool in Purl's marked patch", "line": "It's not the mill. It's my chair. It was the chair the whole time. Can you put a stool in the marked patch?", "answer": "Try the stool"},
		{"id": "listen", "kind": "talk", "label": "Talk to Purl by the mill", "line": "That's better. My aunt had that chair for thirty years. She wore earmuffs. I thought she was cold.", "answer": "Let's listen"},
	]},
	{"id": "marm_tea", "who": "marm", "name": "Tea for two", "rewards": {"hearts": 2, "money": 20}, "steps": [
		{"id": "arrive", "kind": "talk", "line": "The spring boils all by itself. I only have to stand here with a lid.", "answer": "What are you making?"},
		{"id": "mint", "kind": "bring", "item": "kettle_mint", "count": 2, "label": "Pick 2 mint by the spring and bring it to Marm", "line": "It's my brother's tea. The recipe just says 'enough mint'. Pick me two, they grow by the spring.", "answer": "Here is the mint"},
		{"id": "cup", "kind": "find", "mark": "cup", "label": "Look for the cup above the spring", "line": "Now I need a cup. There's one on the stones above the spring. Is there a name under it?"},
		{"id": "table", "kind": "build", "piece": "table", "label": "Build a table in Marm's marked patch", "line": "That's my brother's, then. He's coming for tea and I've only got a crate. Put a table in the marked patch. He needs room for his elbows.", "answer": "The table is ready"},
		{"id": "steam", "kind": "talk", "line": "Good table. He'll be late, he always is. Sit down, you can have his.", "answer": "Pour me a cup"},
	]},
	{"id": "wicket_light", "who": "wicket", "name": "A light below", "rewards": {"hearts": 2, "money": 25}, "steps": [
		{"id": "arrive", "kind": "talk", "line": "There's something blue under the water again. I went in after it. I thought it was my shoes.", "answer": "What lights the lagoon?"},
		{"id": "glass", "kind": "bring", "item": "wood", "count": 3, "label": "Bring 3 wood to Wicket", "line": "I don't know. I'd take a lamp down there, but they're all falling apart. Can you get me three bits of wood for the frames?", "answer": "Here is the wood"},
		{"id": "glint", "kind": "photo", "fish": "wickflash", "label": "Photograph a Wickflash under the lagoon", "line": "It's a fish, a Wickflash. They're under the lagoon. Get close and take a picture, with the fish in the middle. Mine are all of my thumb."},
		{"id": "lamp", "kind": "build", "piece": "lamp", "label": "Build a lamp in Wicket's marked patch", "line": "Look at that. I want one that blue. Put a lamp in the marked patch, and I'll paint the glass. I've got the paint here somewhere.", "answer": "The lamp is standing"},
		{"id": "home", "kind": "talk", "line": "Now I can find the house from the boat. I kept going in at Moth's. Will you leave it on when I'm out?", "answer": "I'll leave it lit"},
	]},
	{"id": "moth_hat", "who": "moth", "name": "The travelling hat", "rewards": {"hearts": 2, "money": 20}, "steps": [
		{"id": "arrive", "kind": "talk", "line": "My hat's gone. I put it down, I looked at a mushroom, and it was gone. I'm not saying it was you.", "answer": "Where did it go?"},
		{"id": "print", "kind": "find", "mark": "tag", "label": "Read the fabric caught on the big mushroom", "line": "There's a bit of cloth stuck on the big mushroom. I haven't touched it. Go and look what colour it is."},
		{"id": "wreck", "kind": "find", "mark": "hat", "label": "Find Moth's hat in the wreck by the west beach", "line": "Purple wool. That's my hat. Then it went downhill. Follow the west beach out to my old skiff and look in the bow, below the water."},
		{"id": "cap", "kind": "bring", "item": "velvet_cap", "count": 2, "label": "Bring 2 Velvet caps to Moth", "line": "It's got a hole in it. Something had a bite. Bring me two Velvet caps for the patch.", "answer": "Here are the caps"},
		{"id": "fire", "kind": "build", "piece": "campfire", "label": "Build a campfire in Moth's marked patch", "line": "Now it has to dry. Build a campfire in the marked patch. I'll hold the hat. Last time it was the socks, and I put them too close.", "answer": "It's ready to light"},
		{"id": "home", "kind": "talk", "line": "It's smaller than it was. It only goes over one ear now. Do you think people will ask?", "answer": "It suits you"},
	]},
	{"id": "tuck_tree", "who": "tuck", "name": "Room at the roots", "rewards": {"hearts": 2, "money": 20}, "steps": [
		{"id": "arrive", "kind": "talk", "line": "I built a tree house. Then the tree grew. The door's up there now, and my ladder's this long.", "answer": "What's next?"},
		{"id": "nuts", "kind": "bring", "item": "bobbin_nut", "count": 2, "label": "Bring 2 Bobbin nuts to Tuck", "line": "I need another tree next to it, for the ladder. Get me two Bobbin nuts. The good ones are on the sunny side of the hill.", "answer": "I found two nuts"},
		{"id": "measure", "kind": "find", "mark": "measure", "label": "Read the height marks on the old trunk", "line": "How fast do they grow? There are marks on the trunk behind the hut. Look at the lowest one, it's easy to miss."},
		{"id": "room", "kind": "build", "piece": "planter", "label": "Build a planter in Tuck's marked patch", "line": "Oh, that's not the tree. That's me when I was four. Put a planter in the marked patch, then. We'll measure this one properly.", "answer": "The planter is ready"},
		{"id": "years", "kind": "talk", "line": "Two nuts, in case something eats one. I'll need the ladder on it by winter. Is that long enough?", "answer": "I'll come back to see"},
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
	"Have you got %s? Mine blew into the sea.",
	"Bring me %s and I'll feed you. I'll feed you anyway, but bring it.",
	"I needed something. I wrote it on my paw. It says %s.",
	"Would you have %s? Please don't tell anybody it's for me.",
	"I'm short of %s. It was on my list, and I used the list to light the stove.",
]

const LETTERS := [
	["There are seeds in here. I dropped the packet, so some of it may be crumbs.", "This is how you make the chime. Don't hang it by your bed. I did.", "A cap. I made it for somebody with a smaller head. No charge.", "Seamfins are where the far bank drops off. Keep your hook shallow. I'd like one.", "I'm coming to see your place. Have you got a gate? Mine's gone."],
	["Seeds. The tin says screws, but I looked, and it's seeds.", "This is how you build my kettle stand. I burnt the first drawing, so I did this one twice.", "An apron. There's a spoon in the pocket. I want the spoon back.", "Brickbacks like the warm side of the bank, away from the boat landing. You'll need a long pan.", "I'm coming over. Don't cook. I'm bringing it."],
	["Seeds. I found them in my shoe. I think they're seeds.", "This is a globe lamp. The round thing's the lamp. The other round thing's soup, sorry.", "A hood, so I can see you in the dark. I walked into you last time.", "There are Wickflashes off the outer point. I'd come and show you, but I can't find the boat.", "I'm coming to visit. I didn't write down when. Leave a lamp on."],
	["Plant these somewhere quiet. If anybody asks, you found them.", "Here's how to build my low seat. It's low so nobody sees you from the path.", "I made you a cape. The pockets are on the inside. I haven't left anything in them. Do look.", "There are Velvet dace behind the caps. Let the hook down slowly. They've seen hooks.", "I'll call on you soon. Please don't tidy. I like to see where people put things."],
	["Seeds. The name's on the envelope. It's on the inside.", "Here's my curved bench. The plank was bent, so I drew it like that.", "A beret. There's a pencil in it. Mind your head when you put it on.", "There's a sandy dip off my hill with Acorn skates in it. They're this wide. The paper isn't.", "I'm coming to see your house. I drew a map. Is yours the island with the pier?"],
]

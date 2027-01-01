class_name ClawWords
## What visitors say at the claw machine. Short, about the thing, and nobody is cross for long.

const START := ["I want that one. No, that one.", "My aunt got a sock out of one once.", "I've got %s and a plan.", "Don't look. I get nervous.", "Left a bit. That's my left."]
const AGAIN := ["Once more. I had it.", "It looked at me. Once more.", "That was only to practise.", "Again. My coin is warm now."]
const SLIPPED := ["It was up. You all saw it.", "It let go on purpose.", "So close. My paws are wet.", "It wants to stay with its friends."]
const MISSED := ["I caught some air.", "That was the floor.", "Was it always that far down?"]
const ENOUGH := ["I'll come back with a longer arm.", "That was my bread money. I'll have soup.", "Well. I liked the lights.", "It's a strong floor. I checked it."]
const WON := ["I've got it. I don't know how.", "It's mine. Nobody breathe.", "Ha. I'll tell them it was easy.", "First time. Nearly."]
const OFF := ["It's asleep.", "Nobody home in there."]
const EMPTY := ["It's empty. I'd only win the hole."]


static func start(n: int, price: int) -> String:
	var line: String = PrintShopData.pick(START, n)
	return line % ("$%d" % price) if line.contains("%s") else line


static func all_lines() -> Array:
	return [start(0, 5), start(1, 5), start(2, 5), start(3, 5), start(4, 5)] + AGAIN + SLIPPED + MISSED + ENOUGH + WON + OFF + EMPTY

# Cooking at home

![A clay stove with a skillet and soup pot beside a kitchen counter and dinner table](cooking/clay-kitchen.webp)

The campfire still cooks through its queue. For cooking by hand, build a **chopping board** on a table or on the clear side of a kitchen counter. The **Kitchen craft** idea in Home costs $120 and opens the clay stove, dinner table and a prep pan you can make at a workbench.

## Chop, flip and stir

- **Hold an ingredient.** Use the hotbar or right click fresh food in the pack. To hold a fish you've caught, open **Fish** in the pack and choose **Hold fish** beside its name.
- **Chop.** Look at the board and click to put the ingredient down. Click three times, leaving a short beat between cuts. Press **E** to take what's on the board. If you're holding an empty prep pan when you take chopped food, the pieces slide into it. Click a stove pan or pot with the prep pan to tip them in.
- **Light the stove.** Hold wood or charcoal and click the little fire door. Charcoal keeps the fire going longer. Click the pan or pot with an ingredient in your paws. Add the rest while the food is still warming, or fill the pan and pot before you light the stove.
- **Pan.** When the edges turn golden, click the pan to toss the food. Wait for the other side to sizzle, then press **E** to take the dish.
- **Pot.** Look at the pot, hold the left mouse button and move the mouse in circles. The spoon follows and the soup swirls. Stir a few times as the bubbles come up. Press **E** when the dish is ready.

![A knife and cut carrots on a wooden board](cooking/chopping-board.webp)
![Food in the air over the pan, beside a simmering pot](cooking/pan-flip.webp)
![A spoon circles a purple soup with little pieces of glowcap](cooking/pot-stir.webp)

A cold stove stops cooking until you add fuel. You can leave ingredients, half-cut food and cooked dishes where they are and come back later. If you leave food on the heat too long it can get a bit dark. You can still eat it.

## Learn a dish

The pan and pot make different things from the same ingredients. Try an egg and glowcap in the pan, or coconut with crab in the pot. Even a mix with no named recipe makes **Mixed pan** or **Odd stew**. Look for the name when you serve it.

Taking a dish teaches you its recipe and leaves the card up on the stove. Right click the stove to turn to the next recipe you've learned. Ingredients you have appear as faint shapes on a nearby chopping board.

Even a one-star dish is a meal. Chopping, flipping at the golden edges and keeping the pot moving earn more stars. Higher stars fill you up more and make the dish's effect last longer. The little stars stay with a dish in your pack or in storage. Dishes with the same stars stack.

## At the table

![Four different dishes on a round dinner table](cooking/table-for-four.webp)

Hold a dish and click a clear place on a table to put down a plate. Anybody can look at it and press **E** to eat. Eat at the same table as another player within a minute and you both get a little extra food and drink.

Islanders take dishes under **Give a present**. Hold the dish you want to give, or offer the best-rated one in your pack. A three-star present earns an extra heart.

You can chop while someone else tends the pot. Everyone sees the food on the board, the spoon in the pot and the moment the pan flips.

## S'mores by the fire

![A marshmallow on a stick turns golden over an island fire](cooking/toast-golden.webp)

- **Cocoa.** Buy cocoa beans at the shop and plant them in a bed like any seed. Cocoa wants plenty of water and a little warmth: outside in winter it grows slower, under a roof or a skylight it doesn't mind. It takes a bit longer than potatoes. Ripe plants hang round orange pods, and picking them gives beans to cook with and to plant again.
- **At the campfire.** Two cocoa beans and a jar of honey make two bars of chocolate. An egg and a jar of honey make three marshmallows. A coconut and a jar of honey make three honey biscuits.
- **Toast.** Hold a marshmallow near any lit fire: a campfire, a lit fireplace, an islander's fire or the autumn festival fire. Hold the left mouse button to hold it out on a stick. After a few seconds it turns golden, then toasty brown, and if you keep going it turns black with a tiny flame. Let go to take it back. A burnt one is still sweet, just a little crunchy. Sitting on an islander's log works too.
- **Squish.** Take a golden one back while you have chocolate and a honey biscuit, and they squish into a s'more right away. A toasted marshmallow, chocolate and a biscuit also make one at the campfire.

A toasted marshmallow gives quick legs for a little while. A s'more fills you up best and gives them for much longer. With **Tap to reel** under Comfort, click once to hold it out and again to take it back.

![Cocoa plants with ripe orange pods in a garden bed](cooking/cocoa-plant.webp)
![Cocoa beans, chocolate, marshmallows, honey biscuits, a toasted and a burnt marshmallow and a s'more](cooking/sweets.webp)
![A marshmallow on fire at the end of a stick](cooking/toast-burnt.webp)
![An islander toasting a marshmallow by their fire at dusk](cooking/islander-toasting.webp)

Friends see your stick and how brown it's getting. In the evening the islanders toast one now and then by their fires, and neighbours do the same at yours.

## Tests and pictures

- `flock /tmp/r3d-fishing-coop.lock tools/test.sh cooking` runs solo, host and guest.
- `flock /tmp/r3d-fishing-pics.lock tools/shots.sh docs/cooking cooking` renders the views at 900 × 600 on the hidden display.
- `flock /tmp/r3d-fishing-coop.lock tools/test.sh smores` grows cocoa, makes every sweet, toasts golden and burnt, and checks the host with a guest. `flock /tmp/r3d-fishing-pics.lock tools/shots.sh docs/cooking smores` renders its pictures.

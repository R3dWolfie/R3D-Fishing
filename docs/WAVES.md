# The sea

The sea rolls. Eight long waves run over the open water, sharp on top and broad below, and how high they stand follows the weather everybody shares: nearly calm in the morning, lively with the wind by day, big in a storm. Where they meet they break and leave foam behind.

Round your home island it stays gentle. Long waves lose their strength over shallow ground, at every beach, and near anything you build at the water. A floor that stood dry stays dry.

What touches the water makes rings: boats draw a wake, paws paddle, stones skip, fish jump, rain falls. Rings spread, meet, and come back from posts and hulls.

Boats have weight. A nutshell leans and swings, a houseboat takes its time, and what's tied to a pier tugs at its rope.

Two rows in Settings are about it. **Waves**, under Comfort, is how far boats lean for you: Calm, Normal, or Lively. The sea itself is the same for everybody. **Rings on the water**, under Picture, turns the rings off for older graphics cards. They're also off with the Light picture.

For the code: `Ocean.height()` in `src/world/ocean.gd` and `sea_high()` in `shaders/sea_level.gdshaderinc` are the same sum, from the same clock. `SeaBed` says how much of the rolling gets to a spot, `SeaRipples` moves the rings on the graphics card, `SeaFloat` is what makes a boat heavy. Run `tools/test.sh waves`. For pictures of the sea alone, run `tools/shots.sh /folder waves:d.open@0.4,w.wake@6`; `waves:shaders,heights` compiles every shader and compares the drawn heights with `Ocean.height()`. `tests/waves_film.tscn` shows the sea in the real game, from the same places each time.

The foam (`sea_lace`), the light in the crests and the path of glitter (`sea_sun_path`) are drawn dot by dot in `shaders/water.gdshader`. With the Light picture its `plain` switch leaves out the finest detail.

Somewhere the sea can lie still as glass: `world.calm.lay(Vector2(x, z), reach)` on the host, `world.calm.lift()` to let the waves come back. There's no wind in it, and by night the stars lie in the water. Everybody sees the same, and boats and swimmers lie still in it too. See `src/world/calm_patch.gd`. `tests/calm_stage.tscn` takes pictures of it.

# Project plan

## Current direction

- A satirical 3D action game with an isometric-style camera and a cartoony, low-poly look inspired by the PlayStation 1 era. The exact camera setup is still open.
- First target: Chromium browsers and Firefox. A Windows PC build is also planned.
- Movement uses WASD. Mouse actions handle combat. The interaction key defaults to F and should be remappable.
- The player cleans up pieces of a streamer's vibe-coded game. The tutorial takes place on a busy beach; collecting 30 pieces brings out the tutorial boss.
- Loot should be purposeful and limited. The story can be funny or serious, while the play stays fun.

The original notes are in [design-notes.md](design-notes.md) and [story.md](story.md).

## Recommended development approach

Use a desktop editor for fast iteration, but treat the browser as a required target from the first prototype. A native PC build is usually simpler to run and debug. Waiting until late in development to test in a browser can expose rendering, input, performance, or hosting issues after too much content depends on them.

Godot 4 with GDScript is a reasonable starting point for this project. Its web export uses the Compatibility renderer and WebGL 2.0. Godot 4 C# projects currently cannot export to web, so use GDScript if browser support remains a requirement. Test in Chromium and Firefox early. [Godot's web export documentation](https://docs.godotengine.org/en/latest/tutorials/export/exporting_for_web.html) covers the current browser requirements and limitations.

The PS1 reference is an art direction, not a requirement to run a PlayStation emulator. We can create that look with original low-poly models, small textures, simple lighting, and a constrained color palette.

## First playable prototype

The small beach prototype has mouse-aimed attacks, two equipped weapon slots, bare hands as the starter weapon, and flipflop and small-rock pickups. Keys 1 and 2 select primary and secondary; left click performs a normal attack and right click performs a special. The selected weapon appears in the PC's hand. The flipflop has a fast low-damage melee attack and a special that applies a 4-second wound for 10% extra damage. The small rock is a fast, short-range projectile; its special charges for 1 second before throwing for 2 damage. Collected extras appear in the inventory display. Current/max HP is shown in each character bar, the bar fill eases toward updated HP, and short floating damage numbers appear on hits. The wounded fan shows a bruise icon with a countdown above its HP bar. The prototype also has a slightly closer default camera, larger HUD text, WASD/arrow movement, camera zoom that shifts toward the player when zoomed in, three vibecode collectibles, one chasing fan, health, sound effects, and an Esc pause menu. The player starts with 10 HP. Each contact hit removes 1 HP. While carrying fragments, two out of every three hits drop one, on an alternating cadence; dropped fragments can be collected again. Press R to restart after losing.

The current scene is still a prototype. Its Web export and pause/resume flow have been manually verified in Brave and Firefox.

## Decisions to settle before building the full tutorial

- Is the camera orthographic (parallel-looking) or perspective? Orthographic is a good first test for a readable isometric view.
- Does the player need to collect all 30 pieces to make the boss appear, or is 30 only a progress goal?
- When a hit makes the player drop a piece, can the boss still appear if the player has already collected 30? Does the dropped piece need to be recollected?
- What does defending do, and how should the ranged weapons behave beyond the first rock prototype?
- What does each heart/HP loss mean for knockback, invulnerability, and recovery? What happens to collected pieces when the player is defeated?
- Which beach obstacles can be pushed past, avoided, or interacted with? The tutorial obstacles are described as annoying but non-damaging.
- What ends the tutorial successfully: defeating the boss, cleaning the beach, or both?
- How long should one tutorial run take?

## Next implementation checkpoint

Expand the beach test into a longer beach tutorial loop with room for NPCs, vibecodes, and garbage. Add 30 collectible fragments, spawn the 50-HP Big Fan once the player reaches 30, and prototype one clear, dodgeable trash-throw attack. Keep the one-time boss trigger active after it fires even if a later hit makes the player drop a fragment. Later, design and add more weapon types, then let the player equip two and store the rest in inventory. Add the boss's other attack types after this basic loop feels good.

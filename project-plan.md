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

Build a small beach test area with:

1. WASD movement and a fixed isometric camera.
2. A few collectible pieces and a visible cleanup counter.
3. One simple enemy or obstacle.
4. One basic attack and a health display.
5. A browser export that runs in Chromium and Firefox, plus a desktop run.

This prototype should answer whether the camera, movement, art direction, and browser performance feel right. After that, expand it into the 30-piece tutorial and boss encounter.

## Decisions to settle before building the full tutorial

- Is the camera orthographic (parallel-looking) or perspective? Orthographic is a good first test for a readable isometric view.
- Does the player need to collect all 30 pieces to make the boss appear, or is 30 only a progress goal?
- When a hit makes the player drop a piece, can the boss still appear if the player has already collected 30? Does the dropped piece need to be recollected?
- What does the mouse do for melee, thrown items, and defense? The notes mention attacks and defending, but do not yet define each action.
- What does each heart/HP loss mean for knockback, invulnerability, and recovery? What happens to collected pieces when the player is defeated?
- Which beach obstacles can be pushed past, avoided, or interacted with? The tutorial obstacles are described as annoying but non-damaging.
- What ends the tutorial successfully: defeating the boss, cleaning the beach, or both?
- How long should one tutorial run take?

## Next implementation checkpoint

Create the Godot project and make the first browser-tested movement prototype. Keep the initial scene small and use placeholder art until the camera and controls feel good. Commit and push after the project opens and runs locally, then again after the first browser export works.

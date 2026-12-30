# Suave

A satirical 3D isometric action game about cleaning up the mess left by a vibe-coded game streamer.

See [project-plan.md](project-plan.md) for the current direction and first prototype plan. Original notes are in [design-notes.md](design-notes.md) and [story.md](story.md).

## Beach movement prototype

Open this folder in Godot 4.3 or newer and run the main scene. The slightly closer default camera and larger HUD text make gameplay details easier to read. The prototype has an orthographic isometric-style camera, WASD/arrow movement, mouse-wheel zoom that shifts toward the player as you zoom in, a solid beach cooler obstacle, three collectible vibe-code fragments, and one pursuing streamer fan. Aim with the mouse. Use **1** and **2** to select the primary and secondary weapon; the selected weapon appears in the PC's hand. Left click uses the normal attack; right click uses the special. The PC starts with bare hands: a quick normal punch and a slower, stronger heavy punch. Walk over the flipflop to equip a fast, low-damage melee weapon; its special applies a 4-second wound that makes the fan take 10% more damage. Walk over the small rock to equip it as a short-range projectile; its special charges for 1 second and then automatically throws for more damage. Walk over extra weapons to store them in the inventory display. Current/max HP appears inside both character bars, and brief floating damage numbers appear when an attack hits. A bruise icon with a countdown appears above the fan's bar while the wound is active. Both characters have simple articulated arms and legs for walk and attack motion. Placeholder sound effects play for sand footsteps, melee swings, impacts, fragment pickups, and dropped fragments. Press Esc to pause; choose **Resume Game** or press Esc again to continue. The player starts with 10 HP; each fan hit costs 1 HP. While carrying fragments, two out of every three hits drop one, on an alternating cadence. Press R to restart after losing.

## Browser export checkpoint

1. In Godot, open **Editor → Manage Export Templates**. If the 4.8 templates are missing, download and install them.
2. Open **Project → Export**, add a **Web** preset, and export to `build/web/index.html`.
3. Run the exported game with **Remote Deploy → Run in Browser** (shortcut: **Shift+F5**), or serve the `build/web` folder with a local HTTP server. Don't open the HTML file directly from disk.
4. Check the build in Chromium and Firefox.

**Browser check complete:** the prototype and pause/resume menu were manually verified in Brave and Firefox.

The project uses Godot's Compatibility renderer for WebGL 2.0. Keep the default single-threaded web export for this first check; threaded web exports need extra cross-origin headers. See [Godot's web export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) for details.

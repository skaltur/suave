# Suave

A satirical 3D isometric action game about cleaning up the mess left by a vibe-coded game streamer.

See [project-plan.md](project-plan.md) for the current direction and first prototype plan. Original notes are in [design-notes.md](design-notes.md) and [story.md](story.md).

## Beach movement prototype

Open this folder in Godot 4.3 or newer and run the main scene. The prototype has an orthographic isometric-style camera, WASD/arrow movement, mouse-wheel zoom that shifts toward the player as you zoom in, a solid beach cooler obstacle, three collectible vibe-code fragments, and one pursuing streamer fan. Both characters have simple articulated arms and legs for walk and attack motion. Placeholder sound effects play for sand footsteps, melee swings, impacts, fragment pickups, and dropped fragments. Walk into fragments to collect them and left-click the fan when close enough to hit it. Press Esc to pause; choose **Resume Game** or press Esc again to continue. The player starts with 10 HP; each fan hit costs 1 HP. While carrying fragments, two out of every three hits drop one, on an alternating cadence. The fan takes three melee hits. Compact HP bars appear above both characters. Press R to restart after losing.

## Browser export checkpoint

1. In Godot, open **Editor → Manage Export Templates**. If the 4.8 templates are missing, download and install them.
2. Open **Project → Export**, add a **Web** preset, and export to `build/web/index.html`.
3. Run the exported game with **Remote Deploy → Run in Browser** (shortcut: **Shift+F5**), or serve the `build/web` folder with a local HTTP server. Don't open the HTML file directly from disk.
4. Check the build in Chromium and Firefox.

**Browser check complete:** the prototype and pause/resume menu were manually verified in Brave and Firefox.

The project uses Godot's Compatibility renderer for WebGL 2.0. Keep the default single-threaded web export for this first check; threaded web exports need extra cross-origin headers. See [Godot's web export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) for details.

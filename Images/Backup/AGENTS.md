# Rake development

Work from ~/Git/Rake with Godot 4.6 and GDScript. The only playable project is the root project.godot. Use scenes/Main.tscn. Leave fresh_start and test_scene alone. Preserve the existing GLB assets and imported animations. Never hand-edit .godot or .import files.

## Current structure
- scripts/Player.gd handles CharacterBody3D movement, jumping and Strike. Use inherited velocity and move_and_slide(). Forward is negative Z.
- scripts/Arena.gd runs the encounter, camera, attack radius, health and HUD.
- scripts/Court.gd builds the dungeon from ROUTES, with one guardian gate per five legs. Verify traversal with godot --headless --fixed-fps 60 --script tests/dungeon.gd.
- Keep input bindings in project.godot. WASD moves, Space jumps, F pulses, R restarts.

## Development saves
When a change affects saved game data or progression, clear Rake's existing character saves once when applying that change. This covers `rake-run.save` and `rake-run-<class>.save` in Rake's Godot user directory. Keep normal game launches and unrelated changes from clearing saves.

## Workflow
1. Inspect relevant files and work on one requested feature at a time. Back up files before editing. Ask before deleting or replacing assets, committing, or pushing.
2. Use real Godot 4 scene syntax. Direct children use parent=".". A MeshInstance3D references a mesh resource. Never invent sub_node tags.
3. After edits run `bash /home/andy/Git/Rake/run-game.sh --check` once in the foreground. Require exit 0 and PASS. Fix reported errors before launching. This headless test exits automatically.
4. To play, run `bash /home/andy/Git/Rake/run-game.sh` with terminal background=true. No trailing &, --editor, or --quit-after. Check the process log for RAKE_READY and errors. A process ID alone proves nothing. Leave the game running for the user. Avoid duplicates and workspace changes.
5. Inspect a rendered frame before claiming a visual fix. Stop if blocked twice and report the exact error.

# Rake development

Work from ~/Git/Rake with Godot 4.6 and GDScript. The only playable project is the root project.godot. Use scenes/Main.tscn. Leave fresh_start and test_scene alone. Preserve the existing GLB assets and imported animations. Never hand-edit .godot or .import files.

## Current structure
- scripts/Player.gd handles CharacterBody3D movement, jumping and Strike. Use inherited velocity and move_and_slide(). Forward is negative Z.
- scripts/Arena.gd runs the encounter, camera, attack radius, health and HUD.
- scripts/Court.gd generates the tiled court and lighting at runtime.
- Keep input bindings in project.godot. WASD moves, Space jumps, F pulses, R restarts.

## Workflow
1. Inspect relevant files and work on one requested feature at a time. Back up files before editing. Ask before deleting or replacing assets, committing, or pushing.
2. Use real Godot 4 scene syntax. Direct children use parent=".". A MeshInstance3D references a mesh resource. Never invent sub_node tags.
3. On a clean checkout run godot --headless --import first. Run these from the project root after edits.

       godot --headless --quit-after 5
       godot --headless --fixed-fps 60 --script tests/smoke.gd

4. Check exit status AND output for errors, including SCRIPT ERROR. Verify the PASS line. Extend tests for new mechanics. Headless checks cannot prove visible rendering. Inspect a rendered frame before claiming a visual fix. The smoke test with a graphical display saves user://court.png.
5. For interactive launches use godot --path /home/andy/Git/Rake with the Hermes terminal background option, never a trailing ampersand. Respect the user's workspace and avoid launching duplicate games. If blocked twice, report the exact error and stop repeating the command.

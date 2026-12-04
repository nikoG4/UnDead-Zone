# Synthetic refuge laboratory

Godot 4.3 stable, Compatibility renderer. This standalone project uses only procedural primitives, with no original game assets, network connection or database.

Open project.godot in Godot on Windows and press F6/F5 (F5 runs the main scene). Or run:

    godot --path lab-client

Headless structural smoke test from repository root:

    godot --headless --path lab-client --script res://smoke.gd

Use WASD to move relative to the camera. Movement uses CharacterBody3D physics and gravity. The smoke test injects a physical W key press and release, checks displacement and stopping. The existing original-model probe is separate and its headless renderer warning remains unresolved. No Windows executable is provided yet.

Left-click a workshop or crate to highlight it; click the ground to clear selection. The smoke test injects mouse input at projected world positions and checks selection and clearing. Clicking ground also moves the survivor directly toward that point. WASD cancels the target; contact with a wall cancels movement rather than routing around it. The smoke test checks arrival at a clear ground target. Navigation around obstacles is not implemented.

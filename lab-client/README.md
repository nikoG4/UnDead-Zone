# Synthetic refuge laboratory

Godot 4.3 stable, Compatibility renderer. This standalone project uses only procedural primitives, with no original game assets, network connection or database.

Open project.godot in Godot on Windows and press F6/F5 (F5 runs the main scene). Or run:

    godot --path lab-client

Headless structural smoke test from repository root:

    godot --headless --path lab-client --script res://smoke.gd

This initial scene is static; movement and input tests are next. The existing original-model probe is separate and its headless renderer warning remains unresolved. No Windows executable is provided yet.

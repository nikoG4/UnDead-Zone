# Synthetic refuge laboratory

Godot 4.3 stable, Compatibility renderer. Standalone procedural primitives only; no original assets, network connection or database.

## Windows quick start

Verified CI build (commit ba41e9e99840af4d762a87f8042e77bfdf1ff7e1):
- [Windows x64 ZIP](https://github.com/nikoG4/UnDead-Zone/actions/runs/47486891428/artifacts/15918682933)
- [Rendered PNG and log](https://github.com/nikoG4/UnDead-Zone/actions/runs/47486891428/artifacts/15919190065)
- [CI run](https://github.com/nikoG4/UnDead-Zone/actions/runs/47486891428)

Artifacts are temporary (7-day retention) and may require GitHub login. Extract the ZIP and run DeadZoneLab.exe. No Godot installation required. Verify the executable from PowerShell:

    Get-FileHash -Algorithm SHA256 .\DeadZoneLab.exe

Expected SHA256 for this specific build: EAF937FC5E3B0B800FB981D39A16063F2760AD47F7258303B89A203FF1762BA0

The executable is unsigned. Windows graphical interaction still requires manual validation; CI verified headless startup, x64 PE format and exit code. Linux CI verified actual input injection, collisions, selection, click movement, A* navigation and a 960x640 render (187 sampled colors). Four renderer errors (Parameter "m" is null) remain in both headless jobs.

## Controls and manual checks

- WASD: camera-relative movement; release to stop.
- Click workshop or crate: select and highlight; ground click clears selection and sets movement target.
- Click across a crate: check that A* routes around it. WASD cancels the route.
- Check HUD, camera and collision boundaries. Navigation uses a static grid, not dynamic obstacle avoidance.

## Rebuild locally

Clone the laboratory branch and open lab-client/project.godot in Godot 4.3 stable; F5 starts the main scene. Install matching export templates via Editor > Manage Export Templates. From repository root in PowerShell:

    powershell -ExecutionPolicy Bypass -File lab-client/export-windows.ps1 -Godot C:\Godot\Godot_v4.3-stable_win64_console.exe

The script imports and exports an unsigned x86_64 executable with embedded PCK into lab-client/exports and prints SHA256. No original assets are required. Local hashes may differ from CI.

Headless smoke test:

    godot --headless --path lab-client --script res://smoke.gd

## Original assets and backend

Texture reference audit is read-only and separate from this client. From repository root with Python 3.9+:

    python tools/texture_audit.py --self-test
    python tools/texture_audit.py --root C:\AuthorizedAssets C:\AuthorizedAssets\model.dae.gz

Original asset audit, animation assembly and Godot-Kotlin integration remain unverified. Do not copy original assets into lab-client or publish them without verified rights.

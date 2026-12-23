# Emberbound — Codea cadet sprite asset handoff

This is an additive asset pack for the existing local Codea project. It does not replace the browser/3D game or the current Codea world.

- `CadetAnimationManifest.json`: 12 transparent atlas PNGs, 96 frames. Idle, walk and run in four facings for two initial appearances.
- `CadetMotionQueue.json`: remaining animation production backlog for all 24 appearance options; not a runtime image catalog.
- `cadets.json` and `Runtime/Cadets/*.png`: original 24 stationary appearance references.
- `CODEX_Emberbound_Local_Project.txt`: directions for integrating these assets with the actual local Codea project.
- `Runtime/Cadets/Motion/`: actual character atlas PNG files.

Copy the required asset paths to the active local Emberbound project, preserving relative paths or explicitly adjusting the project's manifest. Merge the motion manifest with the existing world catalog rather than replacing it. The world art and Lua project are not included in this cadet handoff.

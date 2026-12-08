# Male cadet V2: approved character upgrade

## Art direction
Approved 18-year-old adult first-year dragon rider, lean athletic proportions, short dark modern mullet, light beard stubble, black leather academy uniform with crimson panels and bronze hardware. Semi-realistic cinematic romantasy. Preserve the approved reference rather than regenerating the character from text.

## Provider receipts
- Meshy textured image-to-3D generation: `01a25387-1afc-723d-922c-dfb23b91c441` (succeeded; T2.5, 25,000 target triangles, N1 2K texture; 15 credits).
- Meshy rig check: `01a25389-03b3-7737-a5b1-1f1aeaeb7a88` (succeeded; biped, riggable and animatable; 1 credit).
- Meshy rigging: `01a25389-2886-72a1-968a-ea9217cc7792` (succeeded; Mixamo-compatible skeleton, finger bones, 1.8 m; 5 credits). Meshy reported SUCCEEDED at 100%. Do not submit duplicate provider jobs.

## Integration checklist
- [ ] Retrieve the completed rigged GLB and included animation clips from Meshy. The previous verification report records a free-plan restriction on textured model export; verify the current entitlement before spending more credits. If blocked, preserve this task and ask the owner before any paid upgrade.
- [ ] Inspect geometry, embedded texture, skin weights, finger joints and deformation, particularly elbows, shoulders, hips, boots and jacket panels. Confirm the approved hairstyle and stubble remain readable. Use Blender for repairs if necessary.
- [ ] Normalize to 1.8 m, +Y up, +Z forward, floor-level origin. Respect the male cadet asset budget: at most 25,000 triangles, 2048px texture edge, 12 MiB. Confirm actual counts rather than relying on the generation target.
- [ ] Retarget or bake in-place idle, walk, run, and combat clips on the same rig. Map all required humanoid bones and animation names per `assets/generation-plan.json`. Keep the wardrobe overlay disabled for this already-clothed model until compatible garments are fitted; check existing wardrobe behavior.
- [ ] Confirm source licensing and applicable attribution before publishing the GLB. Record successful provider receipts in the project generation ledger.
- [ ] Run `npm run assets:inspect -- source.glb` and prepare import metadata with exact bone/clip maps, task IDs and license. Run `npm run assets:import -- cadet-male source.glb metadata.json --optimize` and `npm run assets:validate -- --decode-textures`.
- [ ] Run `npm test`, `npm run build`, and `npm run test:browser` against the new model. Verify desktop/mobile controls, all four animations, third-person camera, no clipping or T-pose during gameplay, and no page errors. Report physical-device testing separately.
- [ ] Commit the approved GLB, registry, generation ledger, attribution and verification results together. Retain the existing playable male cadet until the replacement passes checks. Dragon riding pose remains a separate acceptance task.

## Status
V2 generation, rig compatibility and humanoid rigging are confirmed successful. GLB export was attempted and Meshy rejected it with `Please upgrade plan to download models`. No V2 binary has been imported or tested in the game. Do not purchase an upgrade without owner approval. The current playable cadet remains unchanged. This document is not evidence of a completed in-game model.

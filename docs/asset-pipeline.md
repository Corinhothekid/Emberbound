# Asset pipeline

The local registry lists two cadets, a modular leather riding uniform, a practice sword, a courtyard kit, and a dragon. Imports become ready after validation. Check the registry for the current status and the generation ledger for work in progress. Provider access and credit estimates are recorded in the [verification report](verification.md).

## Plan and record work

```sh
npm run assets:plan
npm run assets:plan -- black-dragon
npm run assets:plan -- --lite
npm run assets:cost
```

The plan prints the shared art direction, provider prompts, command arguments, and an itemized estimate. It runs locally and spends zero credits. Use the cadet and uniform prompts to prepare matching reference art for the Meshy image-to-3D route. Meshy N1 supplies a base-color map. Set roughness and metalness in Blender and author extra maps where needed. The dragon plan includes a Tripo dry-run command. For Tripo CLI calls, set `TRIPO_CLIENT_APP=codex` and `TRIPO_DISTRIBUTION_CHANNEL=codex_plugin` in the calling environment.

Use `--lite` for the untextured Meshy 6 Lite route when the account can export only those meshes. The five prepared reference PNGs are under [assets/references](../assets/references). Finish the downloaded geometry in Blender with local materials and any required skin and clips. [Meshy download limits](https://help.meshy.ai/en/articles/15696428-what-is-included-on-the-free-plan)

After provider jobs run, save each task receipt with these fields and record it with `npm run assets:record -- task.json`. One record represents one provider call. Record a cumulative chain charge at the terminal step only if individual step charges are unavailable. Use the same provider task ID to update a submitted record. Use `null` for an estimate or bill the provider has yet to report.

```json
{
  "asset": "cadet-male",
  "provider": "meshy",
  "taskId": "replace-with-provider-task-id",
  "stage": "smart-topology-geometry-and-texture",
  "status": "succeeded",
  "estimatedCredits": 15,
  "billedCredits": 15
}
```

The generation ledger stores estimates and billed credits by provider. Review the account terms and source-art rights before distributing downloaded models. Meshy free-plan output is expected to require CC BY 4.0 attribution. Confirm the terms that govern the actual files and include any required attribution in the project. [Meshy terms](https://www.meshy.ai/terms) · [Tripo terms](https://www.tripo3d.ai/terms)

## Prepare and import the GLB

1. Download the original files with the provider CLI or hosted tool while the task is available. Keep the source files and private provider receipts in your local working directory.
2. In Blender, inspect materials, rigging, scale and animation. Export binary glTF 2.0 with images embedded as PNG or JPEG, with mesh and image compression extensions disabled. Use meters, +Y up, +Z as the model's forward direction, and a floor-level origin. Target 1.8 m for both cadets. Use a reproducible grounded pose for the dragon height, with its wings folded.
3. Run `npm run assets:inspect -- source.glb` to list active nodes, joint names, clip names and texture dimensions. Prepare an import metadata JSON object with `taskIds` for the successful source jobs and a `license` object with `name`, `termsUrl`, `reviewedOn` in ISO date form, and `publicationAllowed`.
4. For rigged assets, add a `bones` map from the required role names in [generation-plan.json](../assets/generation-plan.json) to exact node names, such as `"pelvis": "mixamorig:Hips"`. Optionally override `animations` with a complete map of gameplay names to exact clip names. Add the optional `scale` and `yawOffsetDegrees` only when an inspected import needs a correction. For the courtyard kit, add a `modules` map from each required module name to a distinct mesh node with that piece and its pivot.
5. Import the approved GLB. Add `--optimize` to resize oversized embedded textures and decode all the resulting images. ImageMagick 7 is required for this option. The optimizer preserves the existing PNG or JPEG format and keeps non-image buffer data intact.

```sh
npm run assets:record -- task.json
npm run assets:inspect -- source.glb
npm run assets:import -- cadet-male source.glb metadata.json --optimize
npm run assets:validate -- --decode-textures
npm run assets:validate -- --require-ready --decode-textures
```

A successful import writes a checksummed GLB under `public/assets/models/` and marks its [registry entry](../public/assets/registry.json) ready. Commit the GLB, registry, generation ledger, and applicable asset attribution together. Babylon reads the local registry and GLBs. A failed validation leaves the previous registry entry active.

### Reproduce the Meshy Lite finishes

The scripts use Blender 4.3. The two atlas scripts use Python with NumPy, Pillow, and SciPy. The example expects provider exports in `scratch/meshy-raw/`. Run the cadet steps for each body with the matching reference image and argument (`male` or `female`). Use the finished body GLB when fitting its uniform.

```sh
python scripts/blender/make-cadet-atlas.py assets/references/cadet-male.png scratch/cadet-male-atlas.jpg scratch/cadet-male-profile.json male
blender -b --python-exit-code 1 --python scripts/blender/finish-cadet.py -- scratch/meshy-raw/cadet-male.glb scratch/cadet-male-finished.glb --atlas scratch/cadet-male-atlas.jpg --profile scratch/cadet-male-profile.json --try-heat
python scripts/blender/make-uniform-atlas.py assets/references/rider-uniform.png scratch/leather-atlas.jpg
blender -b --python-exit-code 1 --python scripts/blender/finish-rider-uniform.py -- scratch/meshy-raw/rider-uniform.glb scratch/leather-atlas.jpg scratch/rider-uniform-male.glb --body scratch/cadet-male-finished.glb
blender -b --python-exit-code 1 --python scripts/blender/finish-training-sword.py -- scratch/meshy-raw/training-sword.glb scratch/training-sword-finished.glb
blender -b --python-exit-code 1 --python scripts/blender/finish-courtyard-kit.py -- prepare scratch/meshy-raw/courtyard-kit.glb scratch/courtyard-kit-finished.glb assets/courtyard-layout.json
```

The courtyard layout maps the connected components of this specific generation. Run the courtyard script's `inspect` command after a new generation and update that map. The primary uniform GLB uses the male cadet's bind pose. The separate [female uniform variant](../assets/variants/rider-uniform-female.glb) uses the female rig and passed the same structural and embedded-image checks. Garment clearance in animated poses and in-game swapping still need acceptance. [Asset attribution](../assets/ATTRIBUTION.md)

The validator checks binary layout, texture references and dimensions, skinned mesh attributes, mapped joints and limb hierarchy, mapped clips with finite increasing key times and moving joint channels, and the dragon mount attachment. It enforces per-asset file and triangle budgets from the generation plan. `--decode-textures` fully decodes each embedded image. The default validation command reports pending records, and `--require-ready` makes pending records fail. Use [Khronos glTF Validator](https://github.com/KhronosGroup/glTF-Validator) for broader format conformance and inspect animation and materials in Babylon for visual acceptance.

## Rig and animation fallback

| Asset | Provider output to inspect | Blender fallback |
| --- | --- | --- |
| Cadets | Meshy humanoid rig, included walk and run, and available idle and sword actions | Retarget supported motions onto one consistent humanoid bone convention. Author missing actions in Blender and bake animations into one GLB per cadet. Keep locomotion in place |
| Uniform | Separate clothing with clean edges and compatible fit | Split the garment into jacket, trousers, gloves and boots. Fit it to both cadet bodies, transfer body weights per size, correct shoulder and hip deformation, and test interchangeability across the required cadet motions |
| Courtyard kit | Five reusable, independently placed pieces | Split the generated mesh where its topology supports the required modules, repair open edges, and set snap-aligned pivots. Verify gateway clearance and test tile joins |
| Dragon | Tripo quadruped rig with two workable, independent wing chains where available | Build or extend the armature on the downloaded mesh. Weight all four legs, both wings, the neck and tail. Parent an empty transform named `rider_mount` to the spine with its local origin on the shoulder saddle line |

Tripo supplies body-specific preset motions and may provide idle and quadruped locomotion. The selected plan has yet to verify wing spread, takeoff, flight, glide, or landing motion on this six-limb dragon. Use Blender to author unsupported clips. Key a grounded neutral idle and in-place walk, a separate bilateral wing-spread action, a launch with hind-leg push-off and downstroke, a looping powered flight action, a wide-wing glide with gentle control corrections, and a landing with forefoot contact followed by hindquarters and folded wings. Keep world movement in gameplay and keep the animated mount relative to the spine.

Export all named actions together as baked glTF animations. Review individual clips and transitions at gameplay speeds. Inspect skinned vertices for collapse, cloth for clipping, wing roots for stretching and the rider seat for jumps through the torso. Play the mounted landing sequence in the browser and verify the rider follows the same attachment through takeoff, flight and landing. These checks require the actual downloaded meshes.

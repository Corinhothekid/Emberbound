# Phase 1 verification

## Provider preflight

| Integration | Check | Result |
| --- | --- | --- |
| Meshy | Hosted balance and animation catalog | Verified. Five Meshy 6 Lite jobs completed and all five untextured GLBs were saved locally. The account fell from 100 to 75 credits |
| Tripo | CLI version and network-free plan validation | Official CLI 0.7.2 installed. Dry run passed for v3.1 text-to-model with detailed textures and a 24,000-face target, followed by a free rig check |
| Tripo | Authenticated provider access | Verified after device authorization. The API was reachable and reported 0 available credits and 0 frozen credits. The dragon job was not submitted |
| GitHub | Source publication | The owner created the public repository. The source push succeeded, and the remote default branch and `main` resolved to the tested commit `b8a2e72`. [Emberbound](https://github.com/Corinhothekid/Emberbound) |

The approved generation route used 25 existing credits for five untextured Meshy 6 Lite jobs. There was no purchase or top-up. The account's download allowance covers untextured Lite meshes. The earlier 99-credit T2.5/T2 plan would produce textured models that this account cannot export. Local Blender finishing uses no provider credits. Track each generation in the [ledger](../assets/generation-ledger.json). [Meshy download limits](https://help.meshy.ai/en/articles/15696428-what-is-included-on-the-free-plan)

The validated Tripo proposal uses `tripo-v3.1` (`v3.1-20260211`) for the dragon. Estimated generation is 30 credits, including the detailed texture upgrade. The rig check is free. A compatible auto rig would add 25 credits and retargeting would add 10 credits per compatible clip. Verify both wing chains before approving the rig for production. [Tripo API pricing](https://developers.tripo3d.ai/en/pricing) · [Tripo rigging options](https://developers.tripo3d.ai/en/docs/animations-rig)

## Runtime checks

All five Meshy GLBs passed project validation with full embedded-image decoding. The dragon remains pending and the strict all-assets check reports it.

| Local asset | Triangles | Embedded images | Required clips |
| --- | ---: | ---: | ---: |
| Male cadet | 23,300 | 1 | 4 |
| Female cadet | 23,300 | 1 | 4 |
| Rider uniform, male fit | 13,950 | 1 | 0 |
| Training sword | 3,300 | 2 | 0 |
| Modular courtyard kit | 30,000 | 2 | 0 |

Both cadets are scaled to 1.8 m. Blender renders were used to inspect sampled poses and confirm that idle, walk, run, and unarmed combat produce distinct poses. The female uniform variant also passed local structural and image decoding checks. The generated sword, uniform, and modules are local asset deliverables. The interactive court uses its existing in-engine environment and does not yet expose equipment or outfit swaps.

The production-build Chromium suite passed at both viewport sizes. It covered third-person loading of both cadets, desktop keyboard movement and sprint, jumping, mouse and touch camera drag, touch walking, pause and resume, the portrait rotation hint, and the unavailable-dragon interaction. It observed idle, walk, run, and combat animation states on the desktop cadet and walk on the landscape touch cadet. No page errors or failed application requests were observed. Six unit tests covered movement, collisions, yaw, and the model-independent flight and landing solver.

Physical mobile devices and WebKit remain untested. Dragon mounting, clip integrity, and flight with a real skeleton remain open. The current mounted pose uses the cadet idle clip. A seated pose and animated socket orientation remain open.

## Performance

Measured in Cloud Chromium 156 with SwiftShader software WebGL on a three-vCPU environment. The Playwright suite samples idle animation frames for approximately four seconds after its input checks. Launch time runs from activating Enter the courtyard until the ready state becomes visible.

| Profile | Viewport | Render size | Launch | Mean FPS | 95th-percentile frame |
| --- | --- | --- | ---: | ---: | ---: |
| Desktop | 1280 × 720 | 704 × 396 | 4.64 s | 3.3 | 366.7 ms |
| Touch landscape emulation | 844 × 390 | 703 × 325 | 2.76 s | 4.2 | 466.6 ms |

Software rendering was slow in this sample. These results cover the procedural courtyard with one loaded cadet and do not establish physical-device performance. The models and shaders are loaded after the briefing. The production output includes all five primary GLBs and a deferred 1.12 MB Babylon gameplay chunk (270 kB gzip). Vite warns about large deferred chunks. Hardware targets and full-asset performance remain open.

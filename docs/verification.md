# Phase 1 verification

## Provider preflight

| Integration | Check | Result |
| --- | --- | --- |
| Meshy | Hosted balance and animation catalog | Verified. The response reported 100 credits and 10 remaining downloads. The catalog returned biped idle and sword actions |
| Tripo | CLI version and network-free plan validation | Official CLI 0.7.2 installed. Dry run passed for v3.1 text-to-model with detailed textures and a 24,000-face target, followed by a free rig check |
| Tripo | Authenticated provider access | Unverified. The initial doctor check found no key, and the browser device authorization expired before approval |
| GitHub | Authenticated repository creation | The authenticated owner resolved to `Corinhothekid`. Repository creation returned HTTP 403 from both GraphQL and REST |

Paid asset generation is paused. This work submitted no generation jobs and spent zero provider credits.

The selected Meshy proposal is 99 credits. Five geometry and 2K texture jobs at 15 credits each account for 75, two rig checks at 1 and two rigs at 5 account for 12, and idle and combat actions for each cadet at 3 per action account for 12. Walking and running are included in the rig price. The estimate assumes the reference art is made separately and the courtyard kit begins as one generation. Separate animation exports may hit the reported download allowance. [Meshy API pricing](https://docs.meshy.ai/en/api/pricing)

The validated Tripo proposal uses `tripo-v3.1` (`v3.1-20260211`) for the dragon. Estimated generation is 30 credits, including the detailed texture upgrade. The rig check is free. A compatible auto rig would add 25 credits and retargeting would add 10 credits per compatible clip. Verify both wing chains before approving the rig for production. [Tripo API pricing](https://developers.tripo3d.ai/en/pricing) · [Tripo rigging options](https://developers.tripo3d.ai/en/docs/animations-rig)

## Runtime checks

The asset catalog has six pending GLBs. An isolated fixture exercised import, texture resizing and decoding, and cost recording. The validator rejected a broken texture reference and a missing combat clip. An isolated browser fixture verified Babylon skinned-model loading, a mapped walk clip, disposal, and rejection of an absent mapped animation. Texture and animation integrity for those GLBs, third-person cadet visual acceptance, uniform fit, dragon mounting, and dragon flight with a real skeleton are pending. The production-build Chromium suite passed at desktop and mobile landscape sizes. It covered both cadet choices, keyboard walking, sprinting and jumping, mouse camera drag, touch movement, jumping and camera drag, pause and resume, the portrait rotation hint, and the unavailable-dragon interaction. The suite observed no page errors or failed application requests. Six unit tests covered movement, collisions, yaw, and the flight and landing solver. The current mounted pose uses the cadet idle clip, and the rider follows the mount position with rotation inherited from the dragon root. A seated pose and animated socket orientation remain open. Physical mobile devices and WebKit remain untested.

## Performance

Measured in Cloud Chromium 156 with SwiftShader software WebGL on a three-vCPU environment. The Playwright suite samples idle animation frames for approximately four seconds after its input checks. Launch time runs from activating Enter the courtyard until the ready state becomes visible.

| Profile | Viewport | Render size | Launch | Mean FPS | 95th-percentile frame |
| --- | --- | --- | ---: | ---: | ---: |
| Desktop | 1280 × 720 | 704 × 396 | 2.80 s | 4.2 | 383.3 ms |
| Touch landscape emulation | 844 × 390 | 703 × 325 | 2.69 s | 5.7 | 216.7 ms |

Software rendering was slow in this sample. These results cover the procedural courtyard with no production GLBs and do not establish physical-device performance. The models and shaders are loaded after the briefing. The production output is 3.18 MB before transport compression and includes a deferred 1.12 MB Babylon gameplay chunk (270 kB gzip). Vite warns about large deferred chunks. Hardware targets and full-asset performance remain open.

# Emberbound

Emberbound is an original dragon-rider RPG set at a dark-fantasy military academy. Phase 1 takes place in the Basalt Court, a training courtyard built with Babylon.js, TypeScript, and Vite.

## Run locally

Use Node.js 22.12 or newer and a WebGL-capable browser.

```sh
npm ci
npm run dev
```

Open [localhost on port 3000](http://localhost:3000), choose a cadet, and enter the courtyard. For testing from a phone on the same network, open the development server using the computer’s LAN address and port 3000. Rotate the phone to landscape.

The local asset catalog includes a Meshy-generated training sword. Generated cadet, dragon, uniform, and courtyard models are pending. The courtyard uses in-engine environment geometry. Cadet selection is available, and the camera switches to first person while the selected cadet mesh is unavailable. The briefing illustration is 2D concept art.

## Controls

| Action | Desktop | Mobile landscape |
| --- | --- | --- |
| Move | W, A, S, D or arrow keys | Left thumbstick |
| Look | Drag the scene | Drag the right side |
| Sprint | Shift | Sprint button |
| Jump | Space | Jump button |
| Combat drill with a loaded cadet | Q | Drill button |
| Interact, mount or dismount | E | Mount or Dismount button |
| Take off when mounted | Space | Take off button |
| Rise, descend to land, glide | R, F, C | Rise, Land, Glide buttons |

Dragon interactions and flight require a validated dragon GLB. The in-game status panel reports whether that asset is installed.

## Build and test

```sh
npm test
npm run build
npm run preview
```

With the development server or preview still running, run the browser suite in another terminal. The suite uses a local Chromium binary and defaults to `/usr/bin/chromium`. Override it with `CHROMIUM_PATH`. Set `EMBERBOUND_URL` to test a different local server.

```sh
npm run test:browser
```

Run `npm run assets:validate -- --require-ready` to require a complete asset catalog. The ordinary check accepts explicitly pending entries and rejects invalid entries marked ready. See the [asset pipeline](docs/asset-pipeline.md) for model intake, licensing, clip mapping, and the Blender rigging fallback.

## Phase 1 status

| Status | Scope |
| --- | --- |
| Implemented | Basalt Court, cadet selection, walking, sprinting, jumping, camera controls, touch UI, and local asset intake |
| Implemented, verification pending with production assets | Third-person cadet rendering, clip playback, dragon interaction, rider attachment, takeoff, flight, gliding, landing and dismount |
| Paused | Tripo dragon generation is waiting on account verification. See the generation ledger for ongoing Meshy jobs |
| Incomplete | Modular uniform fit and customization, sword and generated courtyard integration, complete dragon animation set, physical-device performance |

See the [verification report](docs/verification.md) for the test scope and measured performance, and the [roadmap](docs/roadmap.md) for the remaining milestones.

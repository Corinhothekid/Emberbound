# Emberbound

Emberbound is an original dragon-rider RPG set at a dark-fantasy military academy. Phase 1 takes place in the Basalt Court, a training courtyard built with Babylon.js, TypeScript, and Vite.

## Run locally

Use Node.js 22.12 or newer and a WebGL-capable browser.

```sh
npm ci
npm run dev
```

Open [localhost on port 3000](http://localhost:3000), choose a cadet, and enter the courtyard. For testing from a phone on the same network, open the development server using the computer’s LAN address and port 3000. Rotate the phone to landscape.

Both Meshy-generated cadets are playable in third person. The sword, leather uniform, and modular courtyard kit are also stored as finished local GLBs for scene and outfit assembly. The interactive court currently uses the original in-engine environment. The dragon is pending. The briefing illustration is 2D concept art.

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
| Implemented | Basalt Court, cadet selection and third-person rendering, walking, sprinting, jumping, camera controls, touch UI, and local asset intake |
| Implemented, waiting for the dragon GLB | Dragon interaction, rider attachment, takeoff, flight, gliding, landing and dismount |
| Blocked | The authorized Tripo API account has 0 credits. The dragon job requires about 30 |
| Incomplete | In-game wardrobe and garment fit acceptance, sword and generated courtyard integration, complete dragon animation set, physical-device performance |

The Phase 1 source is published on [GitHub](https://github.com/Corinhothekid/Emberbound). See the [verification report](docs/verification.md) for the test scope and measured performance, and the [roadmap](docs/roadmap.md) for the remaining milestones.

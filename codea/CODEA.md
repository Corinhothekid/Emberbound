# Emberbound Codea

First Formation is an offline academy chapter. This Codea edition lives in [Emberbound.codea](Emberbound.codea). It uses the existing repository's Basalt Court setting and approved cadet models.

## Install on iPhone or iPad

1. Back up any existing Codea project with the same name. Use Codea's project export or copy its project folder in Files.
2. Unzip the release in Files if using the packaged download. Copy the complete `Emberbound.codea` folder into Codea's Documents area. If your Codea version imports projects from Files, open the unzipped project there or use the app's import option. Keep the project files and any included artwork together.
3. Confirm the official world pack retains its installed structure.

   ```text
   Codea Documents/
     EmberboundWorldAssets/
       AssetManifest.json
       Runtime/
         … official asset subfolders …
     Emberbound.codea/
       Main.lua
       Info.plist
       OfficialCadets/
       OfficialTerrain/
       … other Lua tabs …
   ```

4. Open Emberbound in Codea, hold the device in landscape, and press Run. Open **Diagnostics** from the title screen to see the indexed file counts and any missing role or file.
5. If the manifest indexes successfully but names differ, add each exact manifest ID or Runtime-relative path to `AssetBindings.lua` and restart the project. The diagnostics identify the semantic roles. Keep the asset files and manifest paths intact. See [Missing assets](MISSING_ASSETS.md) for the current verification status.

Use a current Codea version that supports `asset.documents`, Lua 5.3 or later, and local project execution. Save snapshots use Codea local data on that device.

If the world pack is unavailable, choose **Supplied terrain → Enable** on the title screen. The chapter can use the five included ground tiles while you test the quest and saves. Use **Locations** to reach doors and NPCs that lack sprites. Combat labels show cover and line-of-sight blockers when supplied terrain is enabled. The full world pack supplies the remaining scene artwork and manifest metadata.

## Play the chapter

1. Choose **New cadet**. Set your name, body, home realm, appearance choices, and six starting attribute points. Use **Next** for the remaining settings and **Enroll** to enter Basalt Court. Appearance details display when the corresponding official sprites or layers are available.
2. Tap the ground to walk, tap a visible cadet to speak, or tap a labeled door to use it. **Locations** can route your cadet to a door or NPC. Pinch to zoom.
3. Speak with General Cademir Valestryn in Basalt Court and accept **First Formation**. Fynn joins an empty squad. Other recruits are available around the academy. Inspect your squad and inventory from the bottom bar.
4. Use **Locations → Combat Arena**, speak to the Arena Marshal, then choose **Begin**. During your turn, tap a highlighted tile to spend action points on movement. Select a ranged or melee ability and tap its target. Brace targets your cadet. Choose **End turn** to let the next unit act. Drag to pan the battle map and pinch to zoom.
5. Return to Valestryn after victory to claim your reward. Defeat leaves the assessment available for another attempt. **Inventory** equips items. The quartermaster in the market sells supplies and offers a crafting recipe.
6. Select **Save** in exploration and **Continue** after restarting the project. Travel and key campaign updates also save automatically. Combat resumes from the pre-battle checkpoint after interruption.

## Verification

From the extracted release directory or the GitHub checkout's `codea` directory, run:

```sh
sh tests/run.sh
```

The checks run the campaign and tactical simulation, route the chapter through the academy and arena, exercise save recovery, and run Codea entry points against test doubles. The Codea app, physical iPhone/iPad rendering, installed world pack, and runtime performance still require device verification.

## Scope

This chapter includes the academy facilities and first arena assessment. Home realms, Academy and realm reputation values, and companion trust are represented in the campaign. Traveling through the seven realms, the full academic year, Selection Day, romance, and online features are outside this build. First-year cadets remain unbonded.

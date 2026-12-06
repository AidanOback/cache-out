# Backrooms optimized Roblox import

**For Cache Out gameplay, use [the automatic setup guide](BACKROOMS_GAMEPLAY_PLAYTEST.md).** Sync Rojo and start Play after importing the map. The game now creates native collision, lighting, spawns, the item marker, and Dispatch extraction automatically. The manual kit below is only for an isolated art test place without the Cache Out server scripts.

Use `assets/Backrooms_Optimized/Backrooms_Optimized.fbx` for the new import. The original `assets/Backrooms.blend` and `assets/Backrooms.fbx` remain intact as authoring/reference files.

The new export consolidates the cleaned surfaces into spatial chunks, welds duplicate vertices, and shares one small color-palette texture. Geometry detail, room layout, and the intentional phasing props are retained. Each chunk stays below 9,001 triangles. The export avoids thousands of individual mesh uploads and material splits; exact performance figures are in `assets/Backrooms_Optimized/performance.json`.

Measured export change: **5,440 → 215 mesh assets** (210 visible chunks and five reusable convex collision templates), and **17,770,172 → 8,775,068 bytes** for the FBX. All **407,328** triangles including lettering remain. The shared palette is 112 × 112 pixels. This reduces asset processing and visible object count without decimating the authored forms; Roblox import/join timings have not been measured here.

Collision is separate from rendering. The kit builds anchored native boxes fitted to the original rotated components, plus shared convex meshes for tapered legs and lamps. It removes only boxes fully enclosed by another box of the same prop. It does not place a solid bounding box around a room, shelf, chair, desk, or furniture pile. Stairs retain their individual half-stud risers. Thin decorative wall/ceiling trim remains cosmetic; walls, roofs, floors, and furniture carry movement and weapon-ray collision. The visuals cannot block rays with their chunk bounds.

## Import and assemble once

1. Work in a saved test copy of the place. Remove the previous Backrooms test import from Workspace, or move it into ServerStorage, so two copies do not overlap.
2. Keep `Backrooms_Optimized.fbx` and `Backrooms_palette.png` together in their generated folder. Use Studio's **File → Import** to import the FBX. Set **Scale Unit = Studs**, **Anchored = on**, **Merge Meshes = off**, **Insert Using Scene Position = on**, and **Set Pivot to Scene Origin = on**. Keep all `BR_` visual meshes and `CO_` collision templates selected for import. Do not rename individual meshes. If collision fidelity is offered during import, use **Box** for this initial import; the kit replaces it with the appropriate configuration.
3. Confirm the palette texture appears in the import preview. The `CO_` templates sit off to the side and are removed from Workspace during assembly. They are collision resources, not extra gameplay objects. Do not merge the entire map into a single mesh.
4. Right-click **ServerStorage** in Explorer → **Insert from File…** and choose `assets/Backrooms_Optimized/BackroomsImportKit.rbxmx`. This inserts `BackroomsImportKit`, containing a ModuleScript and serialized geometry data. Nothing runs automatically.
5. Select the imported **map Model** in Explorer. In Studio's **Command Bar**, run:

```luau
require(game.ServerStorage.BackroomsImportKit.Assemble)(game:GetService("Selection"):Get()[1])
```

6. Wait for **“Backrooms ready”** in Output. The assembler rejects missing chunks, inconsistent transforms, incorrect scale, or a second assembly. It adds `FittedCollision`, disables collision/query on the visual chunks, uses `Hull` only on the closed convex collision templates, and sets visual render fidelity to `Automatic`. Save the place. This is an edit-time operation: there is no runtime generation, HTTP download, or mesh construction at join time.
7. For a streaming test place, enable **Workspace.StreamingEnabled** in Properties. Start with **StreamingMinRadius = 64** and **StreamingTargetRadius = 256**. The map and collision model are non-atomic so the whole level does not have to load together. These settings are recommendations to test in the place, not automatic edits to your existing game. Keep authoritative round/loot logic on the server and test distant client effects under streaming.
8. Restore the room lighting in Studio using the existing fixture locations; FBX does not import Blender area lights. The palette preserves base colors, not Blender procedural grain or light emission. This was also a limitation of the previous FBX.

Move or rotate the entire assembled map Model to position it. Keep its visuals and `FittedCollision` together. If reimporting new geometry later, repeat assembly on a fresh model so the collision data matches that export.

## Exact playtest

1. Start a single-player test. Walk downstairs and upstairs outer loops; enter E07 (one tiny box), E02 (phasing doors), and U02 through its west entrance. Confirm the empty rooms remain empty and ceilings remain intact.
2. Walk up and down all six stairs, including the first/last step. Crouch and slide through the annex connections. No invisible slab should cover a stair opening or doorway.
3. Walk around the tilted doors and furniture piles, then stand on accessible furniture. Fire through chair-leg and shelf gaps and at the adjacent wood. Gaps must remain open; the wood must stop movement/shots. For collision inspection in edit mode, temporarily set `FittedCollision` descendants' `Transparency` to `0.7`, then restore `1` before saving. Do not enable visual chunk collision.
4. Sweep the camera at shallow angles over walls, ceilings, floors, and phased furniture. The cleaned surfaces are retained; check the imported result for flicker.
5. Start a four-client server. Rotate the four spawn positions, complete the item approach, visit both levels, and test the existing extraction flow. This asset package does not register a map or alter the gameplay systems.
6. Compare the old and optimized import in separate empty test places. Record import completion time. For game loading, measure three cold joins and three repeat joins on the same device/network, and compare median time until movement and nearby geometry are ready. Under streaming, travel between the far corners and watch for unloaded floors, visual pop-in, and missing effects. Check Developer Console memory and frame time. Local asset counts do not establish a measured Roblox load-time improvement.

## Files and verification

Created: `assets/Backrooms_Optimized/` with the new FBX, texture, Blender review copy, import kit, geometry manifest, performance report, and validation report; this guide; `tools/inspect_backrooms_performance.py`, `tools/optimize_backrooms.py`, `tools/package_backrooms_optimized.py`, `tools/assemble_backrooms_optimized.luau`, and `tools/validate_backrooms_optimized.py`, plus their logs.

Modified: the previous playtest guide receives a link to this import path. No gameplay scripts, Rojo configuration, or source Blender geometry are changed.

The local validation checks the serialized collision geometry, all 426 stair/entrance clearance rays, 192 stair-support rays, 35 ceiling rays, retained visual surface samples, and per-chunk triangle budgets. Studio importer behavior, physics tolerances, and actual client performance still require the tests above.

The editor-kit validation passes **658 checks**, including **60,552** sampled source triangles matched to the optimized surfaces within 0.000008 studs. The automatic gameplay collision edition passes **667 checks**; see `runtime_validation.json`. Additional created helpers are `tools/reexport_backrooms_optimized.py`, `tools/preview_backrooms_optimized.py`, and `tools/inspect_backrooms_optimized_difference.py`.

Implementation follows Roblox's guidance on [mesh and physics performance](https://create.roblox.com/docs/performance-optimization/improve), [collision fidelity](https://create.roblox.com/docs/workspace/collisions), [mesh triangle budgets](https://create.roblox.com/docs/art/modeling/specifications), and [import settings](https://create.roblox.com/docs/studio/importer).

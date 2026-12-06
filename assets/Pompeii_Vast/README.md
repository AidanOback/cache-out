# Pompeii Vast — Vesuvius Reach

Separate art revision: **2.5 times the playable width**, approximately **1,110 studs across**, and **6.25 times the land area**. This folder does not replace the active Rojo map or its voting registration.

Final export: **11,992,124 bytes (~12 MB), 745 meshes, 333,024 triangles**, at most **7,000 triangles per mesh**, and one material per mesh. The editable scene retains 8,681 mesh objects. All **1,303** geometry and FBX round-trip validation checks passed; the Studio setup script also compiles with Luau. Upload time and in-game performance have not been measured in Roblox Studio.

## Files

- `Pompeii_Vast_Editable.blend`: full individual-object scene for editing.
- `Pompeii_Vast.blend`: spatially batched scene matching the FBX.
- `Pompeii_Vast.fbx`: triangulated Roblox import, embedded palette, UVs and vertex colors.
- `Pompeii_Palette.png`: external copy of the embedded color texture.
- `Preview_*.png`: rendered overview, cave, descent, coast, street and crater views.
- `Pompeii_Vast_Manifest.json`: dimensions, route coordinates, markers and export statistics.
- `Pompeii_Vast_Validation.json`: geometry clearance and FBX round-trip results.
- `Pompeii_Vast_ImportSetup.luau`: selected-model-only Studio art setup.

The revised island has expanded Roman districts, colonnades, excavation walls and debris, coastal rocks, boats and vegetation. The volcano retains four approach routes and one spawn anchor per side. Four equal covered descents lead from the extraction terrace to one-way drops into the lower item chamber. Large stone spires, smaller formations, rock ceilings and decorative glowing minerals fill the cavern. Lower escape tunnels lead outside; extracting requires climbing the volcano again. The pedestal is empty until the game supplies the actual objective.

## Import into Roblox Studio

1. Open a separate test place to review this larger edition. Use **File → Import** and select `Pompeii_Vast.fbx`.
2. Keep **Merge Meshes off**, **Import Only As Model on**, **Anchored on**, **Add to Workspace on**, and **Set Pivot to Scene Origin on**. Keep the individual marker meshes included. For a local art test, **Upload to Roblox** can be off; publish/import under your game's owner when integrating it. These settings follow the [Roblox importer documentation](https://create.roblox.com/docs/studio/importer).
3. Import the embedded texture. If using that texture, enable **Ignore Vertex Colors** to avoid multiplying the same palette colors twice. Vertex colors are included as a fallback when testing without textures.
4. Select only the imported top-level Model. In **edit mode**, open Studio's Command Bar and paste the complete contents of `Pompeii_Vast_ImportSetup.luau`. It calibrates the model using the 20-stud ruler, anchors geometry, hides the four spawn/objective/extraction/reference markers, disables decorative collisions and adds ore lights. It does not create active SpawnLocations or touch game scripts.
5. Confirm `SCALE_20_STUDS` measures 20 studs along its widest dimension. The ground foundation should be approximately 1,110 studs across. Leave the hidden anchors inside the model.
6. Ensure meshes containing `_SOLID_` have **CollisionFidelity = PreciseConvexDecomposition**. If the setup script reports it could not assign that property, select those meshes and set it in Properties. Inspect the caves using Studio's collision visualization. Roblox collision geometry is approximate even with this setting; see [Roblox collision documentation](https://create.roblox.com/docs/workspace/collisions).
7. Use the saved Blender views for the intended lighting reference. FBX does not carry over Blender's lighting/world setup; the helper provides basic ore lights, while your place controls overall lighting.

## Exact art playtest

1. With the imported model selected, focus `SPAWN_E_01` in Explorer. Move the edit camera just above the adjacent ruined shelter and use **Play Here**. Repeat from `SPAWN_N_01`, `SPAWN_W_01`, and `SPAWN_S_01`.
2. From every side, walk through the ruins and up that side's volcano route. Check that doors, columns, broken walls and ascent cover have sensible character-scale collision.
3. Jump from the crater rim onto the extraction terrace. Enter each of the four covered descents in separate runs. Check both tunnel walls and overhead clearance; walk off the final lip into the lower chamber.
4. Circle the empty pedestal, take cover behind the tall stone spires, and check that crystals and small decorative debris do not block movement. Confirm the cavern is readable under the test place's lighting.
5. Try to jump back up the descent lip with the game's normal movement settings. It should be a one-way drop. Then leave through each lower escape tunnel, drop outside, and climb back up to extraction.
6. Check the shore, docks, boats, distant scenery and all four spawn shelters. Inspect collision visualization if the character encounters invisible obstructions. Test with the game's actual jump/sprint settings before replacing its active map.

This is an art asset: the hidden markers do not implement pickups, extraction or map voting. The new version needs explicit integration with the existing server map system after Studio review. Blender route tests and FBX validation cannot substitute for Roblox's mesh upload service or its character physics.

## Rebuild

From the repository root, run Blender in background mode with `--factory-startup --python tools/pompeii/build_vast.py`. Run `tools/pompeii/validate_vast.py` in a separate background Blender process after the build. The scripts use the original Pompeii building helpers and layout as their base, and write only into this new asset folder.

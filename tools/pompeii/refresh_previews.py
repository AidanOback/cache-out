"""Refresh source previews after a geometry-only build."""
import bpy
from pathlib import Path
out=Path(__file__).resolve().parents[2]/'assets/Pompeii_Island'
bpy.ops.wm.open_mainfile(filepath=str(out/'Pompeii_Island_Revision3.blend'))
scene=bpy.context.scene;scene.cycles.samples=16
for camera,name in [('CAM_01_IslandOverview','Overview'),('CAM_02_Layout','Layout'),('CAM_03_Crater','Crater'),
                    ('CAM_04_RelicCavern','Cavern'),('CAM_05_PompeiiStreet','Street')]:
    scene.camera=bpy.data.objects[camera];scene.render.resolution_x=1100;scene.render.resolution_y=850
    scene.render.filepath=str(out/('Preview_'+name+'.png'));bpy.ops.render.render(write_still=True)

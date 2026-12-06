"""Render the latest city and exterior skyline for geometry review."""
import bpy, sys
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(root/'assets/city1_spaced.fbx'))
cutaway='--cutaway' in sys.argv
for obj in bpy.context.scene.objects:
    if obj.type!='MESH': continue
    if obj.name.startswith(('GLASS','SPAWN','CITY GAMEPLAY')) or (cutaway and ' FLOOR ' in obj.name and ' FLOOR 00' not in obj.name):
        obj.hide_render=True
    for material in obj.data.materials:
        material.use_nodes=True
        if obj.data.color_attributes:
            color=material.node_tree.nodes.new('ShaderNodeVertexColor'); color.layer_name=obj.data.color_attributes[0].name
            material.node_tree.links.new(color.outputs['Color'],material.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
bpy.ops.object.camera_add(location=(270,-320,300) if cutaway else (475,-525,475))
camera=bpy.context.object
camera.rotation_euler=(Vector((0,0,5))-camera.location).to_track_quat('-Z','Y').to_euler()
camera.data.type='ORTHO'; camera.data.ortho_scale=420 if cutaway else 840
camera.data.clip_end=3000
scene=bpy.context.scene; scene.camera=camera
bpy.ops.object.light_add(type='SUN',location=(0,0,200))
bpy.context.object.rotation_euler=(.4,-.5,-.3); bpy.context.object.data.energy=2
scene.world=bpy.data.worlds.new('PreviewWorld'); scene.world.color=(.35,.35,.35)
scene.render.engine='CYCLES'; scene.cycles.samples=16
scene.render.resolution_x=1200; scene.render.resolution_y=1000; scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.render.filepath=str(root/('tools/city-spaced-cutaway.png' if cutaway else 'tools/city-spaced-overview.png'))
bpy.ops.render.render(write_still=True)

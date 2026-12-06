"""Match the reference's subdued contrast and frame the complete item plaza."""
import bpy
from mathutils import Vector
assert bpy.context.scene.get('CourtyardReferenceApplied')
colors={'Courtyard / pale gray plaster':(.48,.49,.45),'Courtyard / dark green glass':(.012,.027,.02),'Courtyard / blackened window frame':(.015,.018,.015),'Courtyard / dim curtains':(.035,.05,.039),'Courtyard / neglected grass':(.06,.105,.022),'Courtyard / faded grass':(.075,.125,.027)}
for name,color in colors.items():
    m=bpy.data.materials[name]; m.diffuse_color=(*color,1); p=m.node_tree.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*color,1)
    if 'glass' in name:
        p.inputs['Roughness'].default_value=.46; p.inputs['Specular IOR Level'].default_value=.12
for o,power in zip(bpy.data.collections['13 Courtyard light'].objects,[6750,9750,5700,7200]): o.data.energy=power
stone=bpy.data.materials.get('Courtyard / circular warm paving')
if not stone:
    stone=bpy.data.materials['Courtyard / weathered limestone'].copy(); stone.name='Courtyard / circular warm paving'
stone.diffuse_color=(.29,.255,.21,1); stone.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.29,.255,.21,1)
disc=bpy.data.objects['Courtyard round meeting point']; disc.data.materials.clear(); disc.data.materials.append(stone)
cam=bpy.data.objects['CAM_02 Combat hall']; cam.rotation_euler=(Vector((7,12,20))-cam.location).to_track_quat('-Z','Y').to_euler()
bpy.context.scene.render.resolution_x=1500; bpy.context.scene.render.resolution_y=1125
bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath)
result={'saved':bpy.data.filepath,'courtyard_light_watts':29400}

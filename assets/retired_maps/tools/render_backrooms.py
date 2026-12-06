"""Background previews and a mesh-only Roblox import file from the saved scene."""
import bpy, sys
from pathlib import Path
ROOT=Path('C:/Users/Aidan/Desktop/Cache Out')
scene=bpy.context.scene
mode=sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else 'overview'
annex=bool(scene.get('AnnexExpansionApplied'))
for collection in bpy.data.collections: collection.hide_viewport=False
scene.render.engine='CYCLES'; scene.cycles.samples=24; scene.cycles.use_denoising=True
scene.render.resolution_x=1500; scene.render.resolution_y=1100; scene.render.resolution_percentage=100
roof=bpy.data.collections['05 Ceiling - toggle for cutaway']; roof.hide_viewport=False
if mode in {'overview','upper_overview','export'}:
    roof.hide_render=True
    if annex:
        for name in ['22 Annex ground ceilings','23 Annex upper ceilings','26 Annex fixtures','28 Annex ground trim','29 Annex upper trim']:
            bpy.data.collections[name].hide_render=True
        for name in (['21 Annex upper structure','25 Annex upper furniture'] if mode=='overview' else ['20 Annex ground structure','24 Annex ground furniture']):
            bpy.data.collections[name].hide_render=True
    for o in scene.objects:
        if o.get('CourtyardSide') in {'SOUTH','EAST'} and o.location.z>15:
            o.hide_render=True
    scene.camera=bpy.data.objects['CAM_01 Architectural cutaway']
    scene.world.node_tree.nodes['Background'].inputs[1].default_value=.7
    d=bpy.data.lights.new('Preview softbox','AREA'); d.energy=3000000 if annex else 180000; d.shape='DISK'; d.size=500 if annex else 110
    o=bpy.data.objects.new('Preview softbox',d); scene.collection.objects.link(o); o.location=(0,-30,500 if annex else 140)
else:
    roof.hide_render=False
    cameras={'interior':'CAM_02 Combat hall','dispatch':'CAM_03 Dispatch','furniture':'CAM_06 Furniture repository','doors':'CAM_07 Door interference','tiny_box':'CAM_08 One small box','empty':'CAM_09 Empty room','upper':'CAM_10 Upper labyrinth'}
    scene.camera=bpy.data.objects[cameras[mode]]
    if annex:
        for name in ['22 Annex ground ceilings','23 Annex upper ceilings']:bpy.data.collections[name].hide_render=False
        for o in scene.objects:
            if o.type=='LIGHT' and (o.location-scene.camera.location).length>115:o.hide_render=True
    scene.render.resolution_y=1125 if mode=='interior' and scene.get('CourtyardReferenceApplied') else 950
scene.render.filepath=str(ROOT/'assets'/f'Backrooms_{mode}.png')
if mode!='export':bpy.ops.render.render(write_still=True)
if mode in {'overview','export'}:
    # FBX carries diffuse materials; Blender's procedural surface grain stays in the blend.
    bpy.ops.object.select_all(action='DESELECT')
    fonts=[o for o in scene.objects if o.type=='FONT']
    for o in fonts:o.select_set(True)
    if fonts:
        bpy.context.view_layer.objects.active=fonts[0];bpy.ops.object.convert(target='MESH')
    # Templates carry unused palette slots; compact them for unambiguous FBX bindings.
    seen=set()
    for o in scene.objects:
        if o.type!='MESH' or o.data in seen:continue
        if o.data.users>1:o.data=o.data.copy()
        mesh=o.data;seen.add(mesh)
        used=sorted({p.material_index for p in mesh.polygons})
        if not mesh.materials:continue
        materials=[mesh.materials[i] for i in used]
        indices=[used.index(p.material_index) for p in mesh.polygons]
        mesh.materials.clear()
        for material in materials:mesh.materials.append(material)
        for p,index in zip(mesh.polygons,indices):p.material_index=index
    for o in scene.objects:
        if o.type in {'MESH','EMPTY'}: o.select_set(True)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.fbx(filepath=str(ROOT/'assets'/'Backrooms.fbx'),use_selection=True,object_types={'MESH','EMPTY'},axis_forward='-Z',axis_up='Y',apply_unit_scale=False,global_scale=1,bake_anim=False,use_custom_props=True)

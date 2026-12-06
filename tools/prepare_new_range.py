"""Separate mixed glass/steel surfaces and export a Studio-ready copy, never the source."""
import bpy
import bmesh
from pathlib import Path

ROOT = Path('C:/Users/Aidan/Desktop/Cache Out')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath='C:/Users/Aidan/Desktop/PVP Game Assets/ShootingRangeNew_Roblox.fbx')

def style(name):
    for word, key in [('SKY GLASS', 'Glass'), ('Midnight', 'Wall'), ('Teal', 'Teal'),
                      ('Graphite', 'Steel'), ('Ivory', 'Letter'), ('amber', 'Amber'),
                      ('concrete', 'Concrete'), ('rubber', 'Rubber'), ('spray', 'Board')]:
        if word in name:
            return key
    raise ValueError(name)

materials = {}
for obj in list(bpy.context.scene.objects):
    if obj.type != 'MESH':
        continue
    used = sorted({p.material_index for p in obj.data.polygons})
    materials[obj.name] = style(obj.material_slots[used[0]].material.name)
    if len(used) < 2:
        continue
    for index in used:
        key = style(obj.material_slots[index].material.name)
        copy = obj.copy()
        copy.data = obj.data.copy()
        copy.name = obj.name + '__' + key
        bpy.context.collection.objects.link(copy)
        mesh = bmesh.new()
        mesh.from_mesh(copy.data)
        bmesh.ops.delete(mesh, geom=[f for f in mesh.faces if f.material_index != index], context='FACES')
        mesh.to_mesh(copy.data)
        mesh.free()
        material = obj.material_slots[index].material
        copy.data.materials.clear()
        copy.data.materials.append(material)
        for polygon in copy.data.polygons:
            polygon.material_index = 0
        materials[copy.name] = key
    bpy.data.objects.remove(obj, do_unlink=True)

bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.fbx(filepath=str(ROOT / 'assets/ShootingRangeNew_Prepared.fbx'), use_selection=True,
                         object_types={'MESH'}, axis_forward='-Z', axis_up='Y', add_leaf_bones=False,
                         bake_anim=False, path_mode='AUTO')
styles = '''-- Generated from the supplied FBX by tools/prepare_new_range.py.
return {
    Styles = {
        Glass = {Material = Enum.Material.Glass, Color = Color3.fromRGB(167, 220, 234), Transparency = 0.72},
        Wall = {Material = Enum.Material.Metal, Color = Color3.fromRGB(34, 48, 75)},
        Teal = {Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(32, 188, 183)},
        Steel = {Material = Enum.Material.Metal, Color = Color3.fromRGB(62, 77, 94)},
        Letter = {Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(237, 231, 207)},
        Amber = {Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(241, 172, 47)},
        Concrete = {Material = Enum.Material.Concrete, Color = Color3.fromRGB(193, 190, 170)},
        Rubber = {Material = Enum.Material.Rubber, Color = Color3.fromRGB(39, 63, 68)},
        Board = {Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(185, 215, 223)},
    },
    Materials = {
'''
styles += ''.join(f'        ["{name}"] = "{key}",\n' for name, key in sorted(materials.items()))
(ROOT / 'src/shared/NewRangeAppearanceConfig.luau').write_text(styles + '    },\n}\n', encoding='utf-8')
print('Prepared range and', len(materials), 'material assignments')

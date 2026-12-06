import bpy, json
from pathlib import Path
root = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath='C:/Users/Aidan/Desktop/PVP Game Assets/city1.fbx')
def color(material):
    return [round((12.92*v if v <= .0031308 else 1.055*v**(1/2.4)-.055)*255) for v in material.diffuse_color[:3]]
mapping = {'Asphalt':'Asphalt','Brick':'Brick','Concrete':'Concrete','Paving':'Concrete','Steel':'Metal',
           'Glass':'Glass','Extraction safety glass':'Glass','Window':'Glass','Glow':'Neon','Soil':'Ground','Leaf':'Grass'}
materials, names = {}, {}
for obj in bpy.context.scene.objects:
    if obj.type != 'MESH': continue
    mat = obj.material_slots[obj.data.polygons[0].material_index].material
    names[obj.name] = mat.name; materials[mat.name] = color(mat)
lines = ['-- Generated from city1.fbx by tools/build_city_styles.py.', 'return {Styles = {']
for name, rgb in sorted(materials.items()):
    material = mapping.get(name, 'SmoothPlastic')
    lines.append(f'[{json.dumps(name)}] = {{Material = Enum.Material.{material}, Color = Color3.fromRGB({",".join(map(str,rgb))}), Transparency = {0.7 if material=="Glass" else 0}}},')
lines.append('}, Materials = {')
lines.extend(f'[{json.dumps(name)}] = {json.dumps(mat)},' for name,mat in sorted(names.items()))
lines.append('}}')
(root/'src/shared/CityAppearanceConfig.luau').write_text('\n'.join(lines))
print('City styles:',len(names),'meshes;', len(materials),'materials')

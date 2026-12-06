"""Preview the actual Luau parts. No imported assets or game files are rewritten.

python tools/preview_firearms.py
blender --background --factory-startup --python tools/preview_firearms.py -- --render
"""
from pathlib import Path
import json
import sys

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "tools" / "weapon-preview"
OUT.mkdir(exist_ok=True)

if "--render" not in sys.argv:
    import ast
    import subprocess

    tree = ast.parse((ROOT / "tools/test_gameplay.py").read_text())
    constants = {}
    for node in tree.body:
        if isinstance(node, ast.Assign) and isinstance(node.targets[0], ast.Name):
            if node.targets[0].id in ("prelude", "mocks"):
                constants[node.targets[0].id] = ast.literal_eval(node.value)
    source = [constants["prelude"], constants["mocks"], r'''
-- The general gameplay mock only needs yaw; geometry previews need all three Euler axes.
function CFrame.Angles(x, y, z)
    local sx, cx, sy, cy, sz, cz = math.sin(x), math.cos(x), math.sin(y), math.cos(y), math.sin(z), math.cos(z)
    return CFrame.fromMatrix(Vector3.zero,
        Vector3.new(cy*cz, cx*sz+sx*sy*cz, sx*sz-cx*sy*cz),
        Vector3.new(-cy*sz, cx*cz-sx*sy*sz, sx*cz+cx*sy*sz),
        Vector3.new(sy, -sx*cy, cx*cy))
end
''']
    for name in ("WeaponSightConfig", "WeaponVisualConfig", "FirearmGeometry", "WeaponModels"):
        source.append(f'modules.{name} = (function()\n{(ROOT / "src/shared" / (name + ".luau")).read_text()}\nend)()')
    source.append(r'''
for _, id in {"Pistol", "Deagle", "ReliableSMG", "CloseSMG", "BalancedAR", "FastAR", "HeavyAR", "Shotgun", "Sniper"} do
    local model = modules.WeaponModels.Build(id, false)
    local sight = modules.WeaponSightConfig[id]
    local fov = sight.Zoom and math.deg(2 * math.atan(math.tan(math.rad(85 / 2)) / sight.Zoom)) or sight.Fov
    print("SIGHT|" .. id .. "|" .. tostring(model:GetAttribute("SightRearZ")) .. "|"
        .. table.concat({sight.Height, sight.EyeRelief / modules.WeaponVisualConfig.ViewScale, fov}, ","))
    for _, part in model:GetChildren() do
        local values = {}
        for _, v in {part.Size, part.Position, part.CFrame.RightVector, part.CFrame.UpVector, -part.CFrame.LookVector} do
            for _, n in {v.X, v.Y, v.Z} do table.insert(values, tostring(n)) end
        end
        for _, n in part.Color do table.insert(values, tostring(n)) end
        print(id .. "|" .. part.Name .. "|" .. tostring(part.Shape) .. "|" .. table.concat(values, ","))
    end
end
''')
    script = ROOT / "tools/weapon-preview.generated.luau"
    script.write_text("\n".join(source))
    result = subprocess.run([str(ROOT / "tools/luau/luau.exe"), str(script)], capture_output=True, text=True, check=True)
    records, sights = [], {}
    for line in result.stdout.splitlines():
        weapon, name, shape, data = line.split("|")
        if weapon == "SIGHT":
            sights[name] = [float(shape)] + [float(n) for n in data.split(",")]
            continue
        records.append(dict(weapon=weapon, name=name, shape=shape, data=[float(n) for n in data.split(",")]))
    (OUT / "parts.json").write_text(json.dumps(records))
    (OUT / "sights.json").write_text(json.dumps(sights))
    print(f"Exported {len(records)} actual model parts to {OUT}")
else:
    import bpy
    from mathutils import Vector, Matrix

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    records = json.loads((OUT / "parts.json").read_text())
    weapons = list(dict.fromkeys(r["weapon"] for r in records))
    names = ["GLOCK 17", "DESERT EAGLE", "MP5", "UZI", "M4A1", "FAMAS", "AK-47", "REMINGTON 870", "AWP"]
    materials = {}
    def transform(v):
        return Vector((-v[2], v[0], v[1]))
    for r in records:
        d = r["data"]
        index = weapons.index(r["weapon"])
        origin = Vector(((index % 3) * 5.1, 0, -(index // 3) * 2.75))
        if r["shape"] == "Cylinder":
            bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=1, depth=2)
            obj = bpy.context.object
            # Roblox cylinders run along local X; Blender cylinders run along Z.
            obj.scale = (d[1] / 2, d[2] / 2, d[0] / 2)
            right, up, back = [transform(d[i:i+3]) for i in (6, 9, 12)]
            rotation = Matrix((up, back, right)).transposed()
        else:
            bpy.ops.mesh.primitive_cube_add(size=1)
            obj = bpy.context.object
            obj.scale = d[:3]
            rotation = Matrix(tuple(transform(d[i:i+3]) for i in (6, 9, 12))).transposed()
        obj.name = r["weapon"] + "_" + r["name"]
        obj.rotation_euler = rotation.to_euler()
        obj.location = origin + transform(d[3:6])
        color = tuple(d[15:18])
        if color not in materials:
            mat = bpy.data.materials.new(str(color)); mat.use_nodes = True
            bsdf = mat.node_tree.nodes.get("Principled BSDF")
            bsdf.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in color) + (1,)
            bsdf.inputs["Metallic"].default_value = 0.45
            bsdf.inputs["Roughness"].default_value = 0.34
            materials[color] = mat
        obj.data.materials.append(materials[color])
    for i, name in enumerate(names):
        bpy.ops.object.text_add(location=((i % 3) * 5.1 - 1.1, -0.1, -(i // 3) * 2.75 - 1.25), rotation=(1.570796, 0, 0))
        text = bpy.context.object; text.data.body = name; text.data.size = 0.18
    bpy.ops.object.camera_add(location=(5.0, -22, 4.4))
    camera = bpy.context.object
    target = Vector((5.0, 0, -2.8))
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type, camera.data.ortho_scale = "ORTHO", 17.2
    bpy.context.scene.camera = camera
    for location, energy, size in [((3, -7, 8), 2500, 9), ((10, 2, 6), 3000, 8), ((-5, -3, -3), 1000, 7)]:
        bpy.ops.object.light_add(type="AREA", location=location)
        light = bpy.context.object; light.data.energy, light.data.shape, light.data.size = energy, "DISK", size
        light.rotation_euler = (target - light.location).to_track_quat("-Z", "Y").to_euler()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"; scene.cycles.samples = 24
    scene.world.color = (0.12, 0.12, 0.12)
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1800, 1200, 100
    scene.render.image_settings.file_format = "PNG"
    if "--ads" in sys.argv:
        import math
        sights = json.loads((OUT / "sights.json").read_text())
        scene.render.resolution_x, scene.render.resolution_y = 960, 640
        scene.cycles.samples = 12
        camera.data.type, camera.data.sensor_fit = "PERSP", "VERTICAL"
        for weapon in ["BalancedAR", "FastAR", "ReliableSMG", "CloseSMG", "HeavyAR", "Shotgun"]:
            for obj in bpy.context.scene.objects:
                if obj.type in {"MESH", "FONT"}:
                    obj.hide_render = not obj.name.startswith(weapon + "_")
            index = weapons.index(weapon)
            origin = Vector(((index % 3) * 5.1, 0, -(index // 3) * 2.75))
            rear, height, relief, fov = sights[weapon]
            camera.location = origin + Vector((-rear - relief, 0, height))
            camera.rotation_euler = Vector((1, 0, 0)).to_track_quat("-Z", "Y").to_euler()
            camera.data.angle = math.radians(fov)
            scene.render.filepath = str(OUT / (weapon + "-ads.png"))
            bpy.ops.render.render(write_still=True)
        raise SystemExit(0)
    scene.render.filepath = str(OUT / "firearms.png")
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "firearms.blend"))
    bpy.ops.render.render(write_still=True)

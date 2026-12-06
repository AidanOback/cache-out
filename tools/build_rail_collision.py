"""Bake slender, disconnected authored rail segments to native oriented boxes."""
import bpy, bmesh, json
import numpy as np
from pathlib import Path
from mathutils import Vector
root = Path(__file__).resolve().parents[1]
assets = Path('C:/Users/Aidan/Desktop/PVP Game Assets')
result = {}
for variant, filename in [('Earlier','ShootingRangeNew_Roblox.fbx'), ('Wide','ShootingRangeNew_Roblox_WideStairs.fbx'), ('City','city1_before_optimization.fbx')]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(assets / filename))
    boxes = []
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH' or not any(w in obj.name.lower() for w in ['railing','handrail','extraction stair rail']): continue
        bm = bmesh.new(); bm.from_mesh(obj.data)
        pending = set(bm.verts)
        while pending:
            seed = pending.pop(); component = {seed}; stack = [seed]
            while stack:
                for edge in stack.pop().link_edges:
                    for v in edge.verts:
                        if v in pending: pending.remove(v); component.add(v); stack.append(v)
            points = []
            for v in component:
                w = obj.matrix_world @ v.co
                points.append((-w.x,w.z,w.y) if variant == 'City' else (w.x,w.z,-w.y))
            p = np.array(points); mean = p.mean(axis=0)
            _, axes = np.linalg.eigh(np.cov((p-mean).T))
            if np.linalg.det(axes) < 0: axes[:,0] *= -1
            local = (p-mean) @ axes
            low, high = local.min(axis=0),local.max(axis=0)
            size = high-low; center = mean + axes @ ((low+high)/2)
            groups = [p]
            if sorted(size)[1] >= 1.5:
                # Curved tubes are partitioned by short face spans, retaining shared
                # boundary vertices so adjacent collision boxes cannot leave gaps.
                groups_by_cell = {}
                for face in {f for v in component for f in v.link_faces}:
                    world = [obj.matrix_world @ v.co for v in face.verts]
                    coords = [(-w.x,w.z,w.y) if variant == 'City' else (w.x,w.z,-w.y) for w in world]
                    cell = tuple(np.floor(np.mean(coords,axis=0)/3).astype(int))
                    groups_by_cell.setdefault(cell,[]).extend(coords)
                groups = [np.array(v) for v in groups_by_cell.values()]
            for p in groups:
                mean=p.mean(axis=0); _,axes=np.linalg.eigh(np.cov((p-mean).T))
                if np.linalg.det(axes)<0: axes[:,0]*=-1
                local=(p-mean)@axes; low,high=local.min(axis=0),local.max(axis=0)
                size=high-low; center=mean+axes@((low+high)/2)
                assert sorted(size)[1] < 3, (variant,obj.name,size)
                boxes.append([obj.name, [round(max(.12,float(x))+.03,5) for x in size], [round(float(x),5) for x in [*center,*axes.flatten()]]])
        bm.free()
    result[variant] = boxes
    print(variant,'native rail segments',len(boxes))
lines=['-- Generated from authored handrails by tools/build_rail_collision.py.', 'return {']
for variant,boxes in result.items():
    lines.append(variant+' = {')
    for name,size,cf in boxes:
        lines.append('{'+json.dumps(name)+',{'+','.join(map(str,size))+'},{'+','.join(map(str,cf))+'}},')
    lines.append('},')
lines.append('}')
(root/'src/server/RailCollisionData.luau').write_text('\n'.join(lines))

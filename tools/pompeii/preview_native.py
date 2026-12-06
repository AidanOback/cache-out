"""Render the exact Rojo native model as an independent visual check."""
import bpy, math, xml.etree.ElementTree as ET
from pathlib import Path
from mathutils import Vector, Matrix
out=Path(__file__).resolve().parents[2]/'assets/Pompeii_Island'
bpy.ops.wm.open_mainfile(filepath=str(out/'Pompeii_Island_Revision3.blend'))
for o in list(bpy.context.scene.objects):
    if o.type=='MESH':bpy.data.objects.remove(o,do_unlink=True)
inverse=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
batches={}
def linear(v):return v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4
for node in ET.parse(out/'Pompeii_Native.rbxmx').findall('.//Item'):
    p=node.find('Properties')
    if p is None or node.get('class') not in ('Part','WedgePart'):continue
    if float(p.find('float[@name="Transparency"]').text)>.5:continue
    size=[float(p.find('Vector3[@name="size"]/'+a).text) for a in 'XYZ']
    cf=p.find('CoordinateFrame');pos=Vector([float(cf.find(a).text) for a in 'XYZ'])
    rot=Matrix([[float(cf.find('R'+str(i)+str(j)).text) for j in range(3)] for i in range(3)])
    shape=p.find('token[@name="shape"]');shape=shape.text if shape is not None else 'Wedge'
    x,y,z=[v/2 for v in size]
    if shape=='1':
        vs=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
        fs=[(0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)]
    elif shape=='Wedge':
        vs=[(-x,-y,-z),(-x,-y,z),(-x,y,z),(x,-y,-z),(x,-y,z),(x,y,z)]
        fs=[(0,2,1),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)]
    elif shape=='2':
        n=32;vs=[(side*x,math.cos(i*math.tau/n)*y,math.sin(i*math.tau/n)*z) for side in (-1,1) for i in range(n)]
        fs=[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    else:
        n=12;m=8
        vs=[(math.sin(j*math.pi/m)*math.cos(i*math.tau/n)*x,math.cos(j*math.pi/m)*y,math.sin(j*math.pi/m)*math.sin(i*math.tau/n)*z) for j in range(m+1) for i in range(n)]
        fs=[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(m) for i in range(n)]
    col=p.find('Color3');color=tuple(linear(float(col.find(a).text)) for a in ('R','G','B'))
    key=(*color,p.find('token[@name="Material"]').text)
    verts,faces=batches.setdefault(key,([],[]));offset=len(verts)
    verts.extend(inverse@(pos+rot@Vector(v)) for v in vs);faces.extend(tuple(i+offset for i in f) for f in fs)
for key,(verts,faces) in batches.items():
    data=bpy.data.meshes.new('Native');data.from_pydata(verts,[],faces);data.update()
    o=bpy.data.objects.new('Native',data);bpy.context.scene.collection.objects.link(o)
    mat=bpy.data.materials.new('Native');mat.diffuse_color=(*key[:3],1);mat.use_nodes=True
    bsdf=mat.node_tree.nodes.get('Principled BSDF');bsdf.inputs['Base Color'].default_value=(*key[:3],1)
    if key[3]=='288':bsdf.inputs['Emission Color'].default_value=(*key[:3],1);bsdf.inputs['Emission Strength'].default_value=2
    data.materials.append(mat)
scene=bpy.context.scene;scene.cycles.samples=16
scene.render.resolution_x=1100;scene.render.resolution_y=850
for camera,name in [('CAM_01_IslandOverview','Preview_NativeOverview.png'),('CAM_03_Crater','Preview_NativeCrater.png')]:
    scene.camera=bpy.data.objects[camera];scene.render.filepath=str(out/name);bpy.ops.render.render(write_still=True)

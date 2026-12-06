import bpy
result = {
    'file': bpy.data.filepath,
    'objects': [{'name': o.name, 'type': o.type, 'location': list(o.location), 'dimensions': list(o.dimensions)} for o in bpy.context.scene.objects],
    'collections': [c.name for c in bpy.data.collections],
    'scene': bpy.context.scene.name,
}

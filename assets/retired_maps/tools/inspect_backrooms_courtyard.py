import bpy
from pathlib import Path
result={'file':bpy.data.filepath,'dirty':bpy.data.is_dirty,'object_count':len(bpy.context.scene.objects),'collections':{c.name:len(c.objects) for c in bpy.context.scene.collection.children},'key_objects':{name:{'position':list(bpy.data.objects[name].location),'size':list(bpy.data.objects[name].dimensions)} for name in ['Contested records pedestal','CAM_02 Combat hall','EXTRACT_Dispatch'] if name in bpy.data.objects}}

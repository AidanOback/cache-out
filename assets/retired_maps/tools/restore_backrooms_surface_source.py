import bpy
bpy.ops.wm.open_mainfile(filepath='C:/Users/Aidan/Desktop/Cache Out/assets/Backrooms_before_surface_cleanup.blend')
bpy.ops.wm.save_as_mainfile(filepath='C:/Users/Aidan/Desktop/Cache Out/assets/Backrooms.blend')
result={'restored_surface_source':bpy.data.filepath}

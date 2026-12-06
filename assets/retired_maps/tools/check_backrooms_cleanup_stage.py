from pathlib import Path
source=Path('C:/Users/Aidan/Desktop/Cache Out/tools/finish_backrooms_surfaces.py').read_text()
exec(source[:source.index('world_count,world_objects=clean')])
result={'local_count':local_count,'local_objects':local_objects,'ceiling_before':ceiling_before,'ceiling_after_local':ceiling_area(),'matrix_sample':list(bpy.data.objects['Annex L00 ceiling 50'].matrix_world.translation),'location_sample':list(bpy.data.objects['Annex L00 ceiling 50'].location)}

"""Revision 3: four identical descent tunnels and lower chamber exits."""
def revise(g):
    import bpy, math, random
    from mathutils import Vector
    box, arc, ribbon, cylinder, rock, marker, group, polar = [g[k] for k in
        ('box','arc','ribbon','cylinder','rock','marker','group','polar')]
    # Remove superseded geometry rather than stacking another layout on top of it.
    for o in list(bpy.context.scene.objects):
        n=o.name
        if (n.startswith(('CAVE_', 'ESCAPE_', 'CAVERN_InnerRockFace','CAVERN_Stalag','CAVERN_Stalac',
                          'ORE_Exit','ORE_CyanInner','ORE_Vein','ORE_CyanCrystal','ORE_AmberBrazier','FX_AmberUpper','FX_Exit','FX_Inner',
                          'EXTRACTION_Annular','EXTRACTION_NorthExit','EXTRACTION_EastExit',
                          'CHAMBER_', 'RELIC_ChamberCover','RELIC_Visual','SPAWN_Shelter'))
            or ('ASCENT_' in n and any(x in n for x in ('Milestone','Refuge','Buttress','Curb','_Ramp_')))
            or n == 'VOLCANO_HollowRockShell'):
            bpy.data.objects.remove(o,do_unlink=True)
    group('05_ASCENT_ROUTES')
    for route in g['routes']:
        ribbon('ASCENT_'+route['name']+'_Ramp_Continuous',route['points'],14,1.3,'Tuff')
    # Lift the rim wearing surface above the volcano's flat rock cap.
    rim=bpy.data.objects.get('RIM_ContinuousWalkway')
    rim.location.z += .14
    # A simpler, symmetric shell preserves four identical openings at the LOWER level.
    group('04_VOLCANO')
    n=32; profile=[(112,7),(105,10),(87,27),(72,45),(56,64),(49,80),(35,80),(35,7)]
    verts=[polar(r,i*math.tau/n,z) for r,z in profile for i in range(n)]
    faces=[]
    for j in range(len(profile)):
        for i in range(n):
            k=(i+1)%n;nj=(j+1)%len(profile)
            faces.append((j*n+i,j*n+k,nj*n+k,nj*n+i))
    volcano=g['mesh']('VOLCANO_HollowRockShell',verts,faces,'Basalt')
    for label,a in g['CARDINALS']:
        cut=box('_cut',polar(75,a,33.5),(95,15,13),'Basalt',a)
        bpy.context.view_layer.objects.active=volcano
        mod=volcano.modifiers.new('Lower cavern exit','BOOLEAN');mod.operation='DIFFERENCE';mod.solver='EXACT';mod.object=cut
        bpy.ops.object.modifier_apply(modifier=mod.name);bpy.data.objects.remove(cut,do_unlink=True)
    volcano.data.materials.append(g['MATS']['BasaltLight'])
    for p in volcano.data.polygons:p.material_index=int(p.index%7==0)
    # Decorative rocks must not close the newly lowered openings.
    for o in list(bpy.context.scene.objects):
        if o.name.startswith('VOLCANO_LavaOutcrop') and (abs(o.location.x)<18 or abs(o.location.y)<18) and o.location.z<46:
            bpy.data.objects.remove(o,do_unlink=True)
    routes=[]; exits=[]
    for q,(label,a) in enumerate(g['CARDINALS']):
        group('06_EXTRACTION_CHAMBER')
        arc('EXTRACTION_Landing_'+label,19.8,35,54.6,56,a+math.radians(78),a+math.pi/2,'BasaltLight',4)
        arc('CAVE_'+label+'_Canopy',20,35,67,68.2,a,a+math.radians(76),'Basalt',20)
        group('07_RELIC_CAVERN')
        pts=[Vector(polar(26.5,a+math.radians(74)*i/24,56-10*max(0,(i-4)/20))) for i in range(25)]
        ribbon('CAVE_'+label+'_DescentRamp',[Vector(polar(19.8,a,56))]+pts,10,1,'Tuff')
        # Full-height inner rock walls enclose each tunnel. The open end is an 18-stud drop.
        for i in range(3,24):
            t0=a+math.radians(74)*i/24;t1=a+math.radians(74)*(i+1)/24
            arc('CAVE_'+label+'_InnerWall_%02d'%i,20,21.3,28,pts[i].z+9.6,t0,t1,'Basalt',1)
        for i in range(4,24,5):
            t=a+math.radians(74)*i/24
            rock('ORE_'+label+'_Cyan',polar(21.7,t,pts[i].z+4),(.45,.7,1.2),'CyanOre')['collision_role']='decorative'
        routes.append(dict(name=label,points=[list(p) for p in pts],drop_height=18,width=10))
        # Four same-length vaulted exits from the relic floor to the exterior.
        group('08_ONE_WAY_EXITS')
        ptsout=[Vector(polar(r,a,28)) for r in (31,45,60,75,90,105,120)]
        ribbon('ESCAPE_'+label+'_Floor',ptsout,12,1.3,'BasaltLight')
        for sign in (-1,1):
            side=Vector((-math.sin(a),math.cos(a),0))*sign*7.2
            box('ESCAPE_'+label+'_Wall',Vector(polar(76,a,33.5))+side,(90,2.4,13),'Basalt',a)
        # Angled vault shoulders are visibly cave-shaped, with continuous solid collision.
        for sign in (-1,1):
            side=Vector((-math.sin(a),math.cos(a),0))*sign*4.3
            roof=box('ESCAPE_'+label+'_Vault',Vector(polar(76,a,40))+side,(90,7,2),'BasaltLight',a)
            roof.rotation_euler.x=sign*math.radians(24)
        for r in (45,70,96):
            p=Vector(polar(r,a,33))+Vector((-math.sin(a),math.cos(a),0))*6
            rock('ORE_'+label+'_ExitAmber',p,(.5,.6,1.3),'AmberOre')['collision_role']='decorative'
        # A grounded rock face supports the mouth; no floating tunnel or upper exit.
        for sign in (-1,):
            p=Vector(polar(111,a,19))+Vector((-math.sin(a),math.cos(a),0))*sign*11
            box('ESCAPE_'+label+'_RockPier',p,(19,6,22),'Basalt',a)
        # Weathered bluffs bury the masonry vault and carry it continuously to shore level.
        # Use the same rock shapes on each side; leave the 12-stud corridor clear.
        for r in (91,105,118):
            for sign in (-1,):
                state=random.getstate();random.seed(700+int(r)+sign)
                p=Vector(polar(r,a,24))+Vector((-math.sin(a),math.cos(a),0))*sign*12
                face=rock('ESCAPE_'+label+'_BluffFace',p,(11,5,16),'BasaltLight',2)
                face.rotation_euler=(0,0,a)
                random.setstate(state)
            state=random.getstate();random.seed(900+int(r))
            crown=rock('ESCAPE_'+label+'_RockArch',polar(r,a,44),(11,13,4),'BasaltLight',2)
            crown.rotation_euler=(0,0,a);random.setstate(state)
        exits.append(dict(name=label,ledge=polar(120,a,28),length=89,grounded_rock=True,floor_height=28))
        group('03_GROUND_COVER')
        # Spawn protection reads as a ruined Roman shelter rather than anonymous pads.
        side=Vector((-math.sin(a),math.cos(a),0))
        box('SPAWN_'+label+'_RuinBack',polar(212,a,11.5),(2,12,7),'Tuff',a)
        for sign in (-1,1):
            p=Vector(polar(208,a,11.5))+side*sign*6
            box('SPAWN_'+label+'_RedWall',p,(8,1.6,7),'PompeianRed',a)
        box('SPAWN_'+label+'_Cornice',polar(212,a,15.2),(2.8,13,1),'Limestone',a)
    group('11_GAMEPLAY_MARKERS')
    marker('POMPEII_REVISION_3',(0,0,-10),(1,1,1),'revision')
    g['descent_routes']=routes;g['cavepts']=[Vector(p) for p in routes[0]['points']];g['exits']=exits
    g['scene']['design']='Four identical covered descents; 18-stud one-way drops; lower exits; reclimb to extract.'
    # Small masonry reveals separate coincident trim faces without changing routes.
    # Skip gameplay markers and the main flat foundation.
    for i,o in enumerate(bpy.context.scene.objects):
        if o.type!='MESH' or o.get('native_shape')!='Block' or o.get('collision_role')=='marker':continue
        inset=.025 if o.name.startswith(('CAVE_','ESCAPE_','SPAWN_')) else .018+(i%11)*.003
        for axis in range(3):
            lo=min(v.co[axis] for v in o.data.vertices);hi=max(v.co[axis] for v in o.data.vertices)
            if hi-lo<=inset*2:continue
            mid=(lo+hi)/2;factor=(hi-lo-inset)/(hi-lo)
            for v in o.data.vertices:v.co[axis]=mid+(v.co[axis]-mid)*factor

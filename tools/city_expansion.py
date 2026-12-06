"""Author playable replacement towers and inexpensive exterior city scenery."""
import math, random
from mathutils import Matrix, Vector
from shapely import Polygon, LineString

CUBE_FACES=tuple(tuple(reversed(face)) for face in ((0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)))

def build(sources, manifest, conversion):
    rows=[]; window_checks=[]; stair_checks=[]; centers=((96,88),(-88,96),(-96,-88),(88,-96))
    def box(group,name,size,frame,color,kind=None,visible=True):
        size=Vector(size)
        points=[frame@Vector((x*size.x/2,y*size.y/2,z*size.z/2)) for x in (-1,1) for y in (-1,1) for z in (-1,1)]
        if visible:
            sources[name]=(points,[(f,color,False) for f in CUBE_FACES]); manifest.setdefault(group,[]).append(name)
        if kind:
            cf=conversion@frame
            rows.append([name,list(size),[*cf.translation,*[cf[r][c] for r in range(3) for c in range(3)]],kind])
        return points
    concrete=(.42,.47,.48,1); rail=(.11,.17,.19,1); glass=(.08,.25,.3,1)
    for tower,(cx,cy) in enumerate(centers,1):
        group=f'CITY TOWER {tower}'; origin=Matrix.Translation((cx,cy,0))@Matrix.Rotation((tower-1)*math.pi/2,4,'Z')
        color=((.26,.37,.39,1),(.48,.36,.28,1),(.36,.42,.46,1),(.35,.39,.32,1))[tower-1]
        def part(label,size,position,kind='Solid',tint=color,visible=True,rotation=None):
            frame=origin@Matrix.Translation(position)
            if rotation is not None: frame=frame@rotation
            return box(group,f'{group} | {label}',size,frame,tint,kind,visible)
        for level in range(6):
            z=.65+level*12
            part(f'Floor main room {level}',(24 if level==0 else 16,26,.5),(0 if level==0 else -4,0,z-.25),'Walkable',concrete)
            if level>0:
                part(f'Front circulation {level}',(8,4,.5),(8,-11,z-.25),'Walkable',concrete)
                part(f'Rear circulation {level}',(8,4,.5),(8,11,z-.25),'Walkable',concrete)
            # Glazed facades are split into bays, with a full-height ground entrance.
            for side in range(4):
                rot=Matrix.Rotation(side*math.pi/2,4,'Z')
                width=24 if side%2==0 else 26; depth=13 if side%2==0 else 12
                for bay in range(3):
                    x=-width/2+(bay+.5)*width/3
                    door=level==0 and side==0 and bay==1
                    for label,sz,p,k,vis in [
                        ('Header',(width/3,.5,1.3),(x,-depth,z+11.35),'Solid',True),
                        ('Sill',(width/3,.5,.8),(x,-depth,z+.4),'Solid',not door),
                        ('Window',(width/3-.35,.18,9.8),(x,-depth,z+5.7),'Glass',False)]:
                        if (label=='Window' and door) or (label=='Sill' and door): continue
                        local=rot@Matrix.Translation(p)
                        name=f'{group} | {label} {level}-{side}-{bay}'
                        box(group,name,sz,origin@local,glass if k=='Glass' else color,k,vis)
                        if k=='Glass': window_checks.append(rows[-1])
                for post in range(4):
                    x=-width/2+post*width/3
                    box(group,f'{group} | Pillar {level}-{side}-{post}',(.35,.55,10.6),origin@rot@Matrix.Translation((x,-depth,z+5.3)),color,'Solid')
            if level>0:
                part(f'Landing rail {level}',(.14,18,.14),(3.9,0,z+3),'Solid',rail)
                part(f'Landing guard {level}',(.14,18,3),(3.9,0,z+1.5),'Guard',rail,False)
            if level==5: continue
            part(f'Switchback landing {level}',(7.2,3,.5),(8,7.5,z+5.75),'Walkable',concrete)
            for flight in range(2):
                x=6 if flight==0 else 10
                for step in range(12):
                    y=-9+(step+.5)*1.25 if flight==0 else 6-(step+.5)*1.25
                    top=z+flight*6+(step+1)*.5
                    part(f'Stair {level}-{flight}-{step}',(3,1.25,.5),(x,y,top-.25),'Walkable',concrete)
                    stair_checks.append((origin@Vector((x,y,top)),top-z))
                for side in (-1,1):
                    a=Vector((x+side*1.65,-9 if flight==0 else 6,z+flight*6+3))
                    b=Vector((a.x,6 if flight==0 else -9,z+(flight+1)*6+3))
                    along=(b-a).normalized(); up=Vector((0,along.z,-along.y))
                    # Right-handed basis: X cross local Y = local Z (rail direction).
                    basis=Matrix(((1,0,0,0),(0,up.y,along.y,0),(0,up.z,along.z,0),(0,0,0,1)))
                    frame=origin@Matrix.Translation((a+b)/2)@basis
                    label=f'{group} | Rail {level}-{flight}-{side}'
                    box(group,label,(.14,.14,(b-a).length),frame,rail,'Solid')
                    guard=frame.copy(); guard.translation-=Vector((0,0,1.45))
                    box(group,label+' guard',(.14,3.2/abs(up.z),(b-a).length),guard,rail,'Guard',False)
        part('Roof',(24.6,26.6,.65),(0,0,72.975),'Solid',concrete)
    # Separate buildings in staggered depth layers. Irregular setbacks and gaps
    # let the next layer fill the view without joining neighbors into a wall.
    rng=random.Random(7329); count=0; footprints=[]
    for ring,(radius,number) in enumerate(((225,38),(286,46),(350,56))):
        for index in range(number):
            gap=rng.uniform(5,10)
            for attempt in range(500):
                angle=(index+.5+rng.uniform(-.35,.35))/number*math.tau
                setback=radius+rng.uniform(-13,13)
                center=Vector((math.cos(angle)*setback,math.sin(angle)*setback,0))
                width=rng.uniform(18,29); depth=rng.uniform(19,31)
                frame=Matrix.Translation(center)@Matrix.Rotation(rng.uniform(-.1,.1),4,'Z')
                corners=[frame@Vector((x*(width+1)/2,y*(depth+1)/2,0)) for x,y in ((-1,-1),(1,-1),(1,1),(-1,1))]
                footprint=Polygon([(p.x,p.y) for p in corners])
                if all(footprint.distance(previous)>=gap for previous in footprints): break
            else: raise AssertionError(('No clear skyline site',ring,index))
            footprints.append(footprint)
            group=f'CITY SKYLINE {index%8}'; height=rng.randrange(4,12)*12
            tint=rng.choice(((.3,.36,.4,1),(.45,.37,.31,1),(.42,.45,.44,1),(.28,.38,.4,1)))
            label=f'Skyline {ring}-{index}'
            box(group,label,(width,depth,height),frame@Matrix.Translation((0,0,height/2-.5)),tint)
            for level in range(1,int(height/12)):
                for side in (-1,1):
                    box(group,label+f' windows {level}-{side}',(.08,depth-3,6),frame@Matrix.Translation((side*(width/2+.08),0,level*12)),glass)
                    box(group,label+f' facade {level}-{side}',(width-3,.08,6),frame@Matrix.Translation((0,side*(depth/2+.08),level*12)),glass)
            box(group,label+' roof',(width+1,depth+1,.65),frame@Matrix.Translation((0,0,height)),concrete)
            count+=1
    minimum_gap=min(a.distance(b) for index,a in enumerate(footprints) for b in footprints[index+1:])
    assert minimum_gap>=5, ('Exterior buildings touch',minimum_gap)
    # Measure angular coverage while allowing real streets between the buildings.
    coverage=sum(any(p.intersects(LineString([(0,0),(math.cos(i*math.tau/720)*400,math.sin(i*math.tau/720)*400)]))
                     for p in footprints) for i in range(720))/720
    assert coverage>=.90, ('Exterior coverage too sparse',coverage)
    print('Skyline validation:',count,'separate buildings; minimum gap',round(minimum_gap,2),'coverage',round(coverage,3),flush=True)
    # Scenery ground is an annulus, so it cannot overlap the arena floor.
    verts=[]; faces=[]
    for i in range(96):
        a,b=i/96*math.tau,(i+1)/96*math.tau; offset=len(verts)
        verts.extend(Vector((math.cos(t)*r,math.sin(t)*r,-.4)) for r,t in ((158.5,a),(400,a),(400,b),(158.5,b)))
        faces.append(((offset,offset+1,offset+2,offset+3),(.075,.1,.12,1),False))
    sources['Skyline ground']=(verts,faces); manifest['CITY SKYLINE GROUND']=['Skyline ground']
    for index in range(32):
        angle=(index+.5)/32*math.tau
        frame=Matrix.Translation((math.cos(angle)*184,math.sin(angle)*184,0))@Matrix.Rotation(angle,4,'Z')
        label=f'Skyline lamp {index}'; group='CITY SKYLINE LIGHTS'
        box(group,label+' pole',(.4,.4,15),frame@Matrix.Translation((0,0,7.15)),rail)
        box(group,label+' arm',(3.2,.3,.3),frame@Matrix.Translation((-1.4,0,14.2)),rail)
        box(group,label+' hood',(2.8,1.2,.3),frame@Matrix.Translation((-2.6,0,14.05)),rail)
        box(group,label+' lens',(2.5,.95,.12),frame@Matrix.Translation((-2.6,0,13.84)),(.85,.72,.5,1),'ExteriorLight',False)
    return rows,window_checks,stair_checks,count

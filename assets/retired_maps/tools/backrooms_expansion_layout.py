"""Deterministic large annex layout; coordinates are Blender units / Roblox studs."""
CELL=2
GROUND_PATHS=[
 [(80,0),(124,0),(124,60),(188,60),(188,8),(252,8),(252,-68),(332,-68)],
 [(-16,76),(-16,108),(68,108),(68,176),(12,176),(12,256),(-60,256)],
 [(-80,12),(-124,12),(-124,-64),(-208,-64),(-208,32),(-300,32),(-300,120)],
 [(42,-76),(42,-120),(-32,-120),(-32,-196),(64,-196),(64,-276),(160,-276)],
 [(-324,-260),(-168,-260),(-168,-276),(160,-276),(160,-244),(324,-244),(324,-68),(332,-68),(332,220),(240,220),(240,272),(12,272),(12,256),(-300,256),(-300,120),(-324,120),(-324,-260)],
 [(252,8),(252,180),(332,180)],
 [(-124,12),(-124,112),(-300,112)],
 [(-124,112),(-16,112)],
 [(68,176),(188,176),(188,60)],
 [(-208,-64),(-208,-196),(-32,-196)],
 [(64,-196),(252,-196),(252,-68)],
 [(188,-108),(188,8)],
 [(-208,32),(-212,32),(-212,72)],
 [(68,176),(84,176),(84,188)],
 [(-100,-276),(-100,-264)],
]
UPPER_PATHS=[
 [(64,56),(120,56)], [(-24,62),(-24,112)], [(-64,56),(-112,56)],
 [(-112,-112),(120,-112),(120,112),(-112,112),(-112,-112)],
 [(120,112),(212,112),(212,224),(-212,224),(-212,-216),(224,-216),(224,112),(120,112)],
 [(-212,64),(-276,64),(-276,168),(-212,168)],
 [(224,-144),(292,-144),(292,32),(224,32)],
 [(-112,-32),(-212,-32)], [(120,-48),(224,-48)],
 [(-100,-216),(-100,-112)], [(84,224),(84,112)],
    [(188,-60),(188,-48),(224,-48)],
    [(120,-100),(164,-100)],
]
# name, center, dimensions, furnishing theme. Empty rooms contain no prop scatter.
GROUND_ROOMS=[
 ('E01 / Empty reception',(132,-48),(64,48),'empty'),
 ('E02 / Door interference',(186,108),(72,64),'doors'),
 ('E03 / Furniture repository',(276,56),(72,56),'pile'),
 ('E04 / Vacant hall',(310,-142),(88,80),'empty'),
 ('E05 / Desks without work',(208,-156),(64,64),'desks'),
 ('E06 / Chair accumulation',(316,164),(88,72),'chairs'),
 ('E07 / One small box',(320,260),(80,64),'tiny_box'),
 ('N01 / Waiting forever',(180,272),(88,60),'waiting'),
 ('N02 / Misplaced wardrobes',(72,254),(64,72),'phased'),
 ('N03 / Nothing here',(-60,216),(80,64),'empty'),
 ('N04 / Single chair',(-124,278),(80,48),'lonely_chair'),
 ('N05 / Archive overflow',(-218,206),(88,80),'archive'),
 ('N06 / Empty returns',(-310,262),(88,72),'empty'),
 ('N07 / Repeating cubicles',(-116,132),(80,64),'cubicles'),
 ('N08 / Meeting adjourned',(12,124),(64,60),'meeting'),
 ('W01 / Misaligned storage',(-302,166),(80,60),'phased'),
 ('W02 / Large vacancy',(-320,54),(80,80),'empty'),
 ('W03 / Furniture compression',(-238,-22),(76,64),'pile'),
 ('W04 / Unassigned room',(-132,-132),(72,64),'empty'),
 ('W05 / Chairs facing nowhere',(-230,-150),(92,80),'chairs'),
 ('W06 / Domestic storage',(-322,-222),(76,72),'archive'),
 ('W07 / Empty annex',(-212,-280),(88,60),'empty'),
 ('S01 / Vacant utility',(-76,-292),(72,36),'empty'),
 ('S02 / Offset workstations',(14,-258),(72,60),'desks'),
 ('S03 / Long meeting',(120,-242),(72,64),'meeting'),
 ('S04 / Unused department',(214,-276),(72,64),'empty'),
 ('S05 / Buried furniture',(304,-278),(80,60),'phased'),
 ('S06 / Cabinet queue',(120,-124),(80,56),'archive'),
 ('S07 / Filing drift',(-24,-196),(80,64),'archive'),
 ('E08 / Wrong waiting room',(256,-52),(80,52),'waiting'),
 ('E09 / Empty conference',(196,190),(76,60),'empty'),
 ('W08 / Copy department',(-246,102),(64,56),'desks'),
 ('W09 / One table',(-188,64),(64,48),'lonely_table'),
]
UPPER_ROOMS=[
 ('U01 / Displaced lounge',(164,56),(64,64),'waiting'),
 ('U02 / Upper workstations',(166,-100),(64,56),'desks'),
 ('U03 / Empty balcony office',(276,88),(72,64),'empty'),
 ('U04 / Tall cupboards',(284,-32),(64,64),'phased'),
 ('U05 / Late meeting',(280,-198),(80,60),'meeting'),
 ('U06 / Document mountain',(140,-260),(80,64),'pile'),
 ('U07 / No assignment',(24,-238),(72,72),'empty'),
 ('U08 / Bare office',(-164,-160),(56,64),'empty'),
 ('U09 / Repeated desks',(-272,-154),(72,72),'cubicles'),
 ('U10 / Cabinet warehouse',(-280,-48),(80,64),'archive'),
 ('U11 / Misplaced doors',(-264,112),(64,60),'doors'),
 ('U12 / One chair upstairs',(-140,166),(64,64),'lonely_chair'),
 ('U13 / Empty north office',(-112,268),(88,60),'empty'),
 ('U14 / Sealed files',(-8,264),(72,56),'archive'),
 ('U15 / Furniture drift',(132,262),(72,60),'phased'),
 ('U16 / Waiting room 16',(268,210),(80,72),'waiting'),
 ('U17 / Empty intersection',(20,162),(72,56),'empty'),
 ('U18 / Incorrect meeting',(-154,8),(64,64),'meeting'),
 ('U19 / Archive stacks',(-68,-164),(56,60),'archive'),
 ('U20 / Rooms repeated',(52,-160),(64,48),'desks'),
 ('U21 / Empty northwest',(-286,242),(80,56),'empty'),
]
STAIRS=[('ANNEX EAST',188,-96),('ANNEX WEST',-212,84),('ANNEX NORTH',84,188),('ANNEX SOUTH',-100,-252)]

def rect(cells,bounds):
    x1,y1,x2,y2=bounds
    for x in range(int(x1//2),int(x2//2)):
        for y in range(int(y1//2),int(y2//2)): cells.add((x,y))
def passage(cells,a,b,width):
    assert a[0]==b[0] or a[1]==b[1], (a,b)
    rect(cells,(min(a[0],b[0])-width/2,min(a[1],b[1])-width/2,max(a[0],b[0])+width/2,max(a[1],b[1])+width/2))
def closest(point,paths):
    x,y=point; candidates=[]
    for route in paths:
        for a,b in zip(route,route[1:]):
            q=(max(min(a[0],b[0]),min(x,max(a[0],b[0]))),max(min(a[1],b[1]),min(y,max(a[1],b[1]))))
            candidates.append(q)
    return min(candidates,key=lambda q:(q[0]-x)**2+(q[1]-y)**2)
def generate(level):
    cells=set(); paths=GROUND_PATHS if level==0 else UPPER_PATHS; rooms=GROUND_ROOMS if level==0 else UPPER_ROOMS
    corridors=[]
    for route in paths:
        for a,b in zip(route,route[1:]): passage(cells,a,b,24 if level==0 else 20); corridors.append((a,b))
    records=[]
    for name,(x,y),(w,d),kind in rooms:
        bounds=(x-w/2,y-d/2,x+w/2,y+d/2); rect(cells,bounds)
        q=closest((x,y),paths); corner=(q[0],y)
        for a,b in [((x,y),corner),(corner,q)]:
            if a!=b: passage(cells,a,b,16); corridors.append((a,b))
        records.append({'name':name,'center':[x,y,level],'size':[w,d,15],'bounds':list(bounds),'theme':kind,'connection':list(q)})
    for label,x,y0 in STAIRS:
        if level==0: rect(cells,(x-16,y0-12,x+16,y0+48))
        else:
            rect(cells,(x-8,y0+36,x+8,y0+48))
            # Shaft is open in the upstairs slab for the whole flight.
            for p in list(cells):
                if x-6<=2*p[0]<x+6 and y0<=2*p[1]<y0+36: cells.remove(p)
    if level==0:
        # Existing courtyard and its original approach rooms are retained verbatim.
        cells={p for p in cells if not (-80<=2*p[0]<80 and -76<=2*p[1]<76)}
    else:
        cells={p for p in cells if not (-64<=2*p[0]<64 and -38<=2*p[1]<62)}
    return cells,records,corridors

def merged_rects(cells):
    remaining=set(cells)
    while remaining:
        x,y=min(remaining,key=lambda p:(p[1],p[0])); end=x
        while (end+1,y) in remaining: end+=1
        top=y
        while all((i,top+1) in remaining for i in range(x,end+1)): top+=1
        for i in range(x,end+1):
            for j in range(y,top+1): remaining.remove((i,j))
        yield (2*x,2*y,2*(end+1),2*(top+1))

"""Low-poly, instanced period furniture. Each prop is one mesh with real components."""
import bpy, math
from mathutils import Matrix, Vector, Euler

FACES=[(2,6,4,0),(5,7,3,1),(4,5,1,0),(3,7,6,2),(1,3,2,0),(6,7,5,4)]
CORNERS=[(-.5,-.5,-.5),(-.5,-.5,.5),(-.5,.5,-.5),(-.5,.5,.5),(.5,-.5,-.5),(.5,-.5,.5),(.5,.5,-.5),(.5,.5,.5)]
class Furniture:
    def __init__(self,materials,collection): self.materials=materials; self.collection=collection; self.cache={}
    def template(self,kind):
        if kind in self.cache: return self.cache[kind]
        vv=[]; ff=[]; indices=[]
        keys=list(self.materials)
        def box(p,s,m='wood',rot=(0,0,0)):
            frame=Matrix.Translation(p)@Euler(tuple(math.radians(a) for a in rot)).to_matrix().to_4x4(); start=len(vv)
            vv.extend([frame@Vector((x*s[0],y*s[1],z*s[2])) for x,y,z in CORNERS]); ff.extend([tuple(start+i for i in f) for f in FACES]); indices.extend([keys.index(m)]*6)
        def cone(p,r1,r2,h,m='metal',n=16):
            start=len(vv)
            for z,r in [(p[2]-h/2,r1),(p[2]+h/2,r2)]:
                vv.extend([(p[0]+r*math.cos(a*math.tau/n),p[1]+r*math.sin(a*math.tau/n),z) for a in range(n)])
            ff.append(tuple(start+i for i in reversed(range(n)))); indices.append(keys.index(m))
            ff.append(tuple(start+n+i for i in range(n))); indices.append(keys.index(m))
            for i in range(n): ff.append((start+i,start+(i+1)%n,start+n+(i+1)%n,start+n+i)); indices.append(keys.index(m))
        def legs(w,d,h=2.7):
            for x in [-w/2+.3,w/2-.3]:
                for y in [-d/2+.3,d/2-.3]: cone((x,y,h/2),.12,.18,h,'wood',8)
        if kind in {'chair','armchair'}:
            legs(2.6,2.5,2.3); box((0,0,2.45),(2.8,2.7,.5),'fabric'); box((0,1.12,4.1),(2.75,.5,3.2),'fabric',(-7,0,0))
            for x in [-1.38,1.38]:
                box((x,.75,3.3),(.16,.22,2.8)); box((x,0,3.45),(.25,2.6,.25))
            if kind=='armchair':
                for x in [-1.6,1.6]: box((x,0,2.95),(.55,2.9,1.55),'fabric')
        elif kind in {'desk','table'}:
            box((0,0,3.3),(7.5,3.6,.32)); legs(7,3.1,3.15)
            if kind=='desk':
                box((2.25,0,1.9),(2.3,3.1,2.5))
                for z in [1.05,1.85,2.65]:
                    box((2.25,-1.59,z),(2.12,.12,.66),'wood_light'); box((2.25,-1.7,z),(.7,.09,.1),'metal')
                box((-1.3,.2,3.5),(1.8,1.2,.08),'paper'); box((-.3,.8,3.7),(.4,.4,.7),'metal')
        elif kind in {'cabinet','wardrobe'}:
            w=4.5 if kind=='cabinet' else 5.5; h=6 if kind=='cabinet' else 10
            box((0,0,h/2),(w,2.7,h)); box((0,0,h+.12),(w+.2,2.9,.24),'wood_light')
            if kind=='cabinet':
                for i in range(5):
                    z=.7+i*1.1; box((0,-1.4,z),(w-.28,.13,.96),'wood_light'); box((0,-1.53,z),(1.0,.1,.12),'metal')
            else:
                for x in [-w/4,w/4]:
                    box((x,-1.41,h/2),(w/2-.18,.18,h-.4),'wood_light'); box((x,-1.54,5),(.13,.12,.65),'metal')
                    for z in [2.6,7.5]: box((x,-1.54,z),(w/2-.55,.07,3.7),'wood')
        elif kind=='shelf':
            for x in [-2.8,2.8]: box((x,0,4.5),(.3,2.3,9))
            box((0,1.1,4.5),(5.8,.2,9))
            for z in [.3,2.5,4.7,6.9,8.9]: box((0,0,z),(5.8,2.3,.22),'wood_light')
            for i in range(9): box((-2.3+(i%3)*1.7,.1,1.25+(i//3)*2.2),(1.25,1.6,1.6),'paper')
        elif kind=='sofa':
            legs(9,3.6,.7); box((0,0,1.15),(9,3.7,1.3)); box((0,1.55,2.9),(9,.8,3.4),'fabric')
            for x in [-4.5,4.5]: box((x,0,2.3),(.8,3.8,2.5),'fabric')
            for x in [-2.8,0,2.8]: box((x,-.1,2),(2.65,2.9,.75),'fabric')
        elif kind=='lamp':
            cone((0,0,.1),.65,.65,.2,'metal'); cone((0,0,2.6),.09,.09,5,'metal')
            cone((0,0,5.7),1.15,.55,1.65,'shade',24); cone((0,0,6.6),.1,.1,.2,'metal')
        elif kind=='door':
            # Full-size ordinary wooden door: stile, rails, four recessed panels, hinges, knob.
            box((0,0,4.6),(4.3,.28,9.2),'door')
            for side in [-1,1]:
                for x in [-1.02,1.02]:
                    for z,h in [(2.25,3.35),(6.65,3.75)]:
                        box((x,side*.155,z),(1.72,.07,h),'wood')
                        for xx in [-.89,.89]: box((x+xx,side*.2,z),(.1,.09,h+.14),'wood_light')
                        for zz in [-h/2,h/2]: box((x,side*.2,z+zz),(1.88,.09,.1),'wood_light')
                box((-1.65,side*.28,4.4),(.3,.3,.3),'brass')
            for z in [1.2,4.5,8.0]: box((2.17,0,z),(.12,.45,.42),'metal')
        elif kind=='box':
            box((0,0,.3),(.6,.6,.6),'cardboard'); box((0,0,.607),(.12,.61,.015),'tape'); box((0,-.306,.43),(.12,.012,.35),'tape')
        elif kind=='crate':
            box((0,0,1.5),(3,3,3),'cardboard'); box((0,0,3.015),(.28,3.02,.04),'tape')
        elif kind=='cubicle':
            box((0,2,3),(9,.3,6),'panel'); box((-4.4,0,3),(.3,4,6),'panel'); box((0,0,3.1),(8.5,3.6,.25),'wood_light')
            for x in [-3.5,3.5]: box((x,.4,1.5),(.2,.3,3),'metal')
            box((0,.9,4.3),(2.6,.65,1.8),'metal'); box((0,.54,4.3),(2.15,.03,1.4),'screen'); box((0,-.4,3.3),(2.1,.7,.12),'metal')
        else: raise ValueError(kind)
        mesh=bpy.data.meshes.new('Annex furniture / '+kind); mesh.from_pydata(vv,[],ff)
        for m in self.materials.values(): mesh.materials.append(m)
        for p,i in zip(mesh.polygons,indices): p.material_index=i
        self.cache[kind]=mesh; return mesh
    def place(self,name,kind,position,rotation=(0,0,0),scale=1):
        o=bpy.data.objects.new(name,self.template(kind)); self.collection.objects.link(o); o.location=position; o.rotation_euler=tuple(math.radians(a) for a in rotation); o.scale=(scale,scale,scale); o['PropType']=kind; o['CollisionRole']='Furniture'; return o

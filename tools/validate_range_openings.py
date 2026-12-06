"""Check that generated collider footprints leave the actual staircase headroom open."""
import json, math
from pathlib import Path
root = Path(__file__).resolve().parents[1]
data = json.loads((root/'tools/range-collision-triangles.json').read_text())['Wide']
meshes = json.loads((root/'tools/wide-range-inspection.json').read_text())
def inside(tri, x, z):
    ax,az,bx,bz,cx,cz=tri[0],tri[2],tri[3],tri[5],tri[6],tri[8]
    det=(bz-cz)*(ax-cx)+(cx-bx)*(az-cz)
    if abs(det)<1e-8:return False
    u=((bz-cz)*(x-cx)+(cx-bx)*(z-cz))/det
    v=((cz-az)*(x-cx)+(ax-cx)*(z-cz))/det
    return u>1e-5 and v>1e-5 and u+v<1-1e-5
blocked=[]; checked=0
for mesh in meshes:
    if 'WIDE_STEP' not in mesh['name']:continue
    # Use the center of the authored step's bounds as the walking line.
    lo,hi=mesh['min'],mesh['max']; x=(lo[0]+hi[0])/2; z=-(lo[1]+hi[1])/2; y=hi[2]
    checked+=1
    for name, tris in data.items():
        if any(y+.2 < t[1] < y+8 and inside(t,x,z) for t in tris): blocked.append((mesh['name'],name));break
assert not blocked, blocked[:20]
print(f'All {checked} wide stair walking centers have eight source units of collider headroom.')

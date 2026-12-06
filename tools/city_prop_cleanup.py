"""Remove intersecting street props as whole assemblies, preserving their parts."""
import re
from collections import defaultdict


def assembly(name):
    match = re.search(r'\.(\d+)$', name)
    index = int(match[1]) if match else 0
    base = name[:match.start()] if match else name
    groups = (
        ('Tree', {'Raised street planter': 1, 'Planter soil': 1, 'Tree trunk': 1, 'Faceted urban tree canopy': 3}),
        ('Planter', {'Plaza cover planter': 1, 'Plaza shrub': 1}),
        ('Lamp', {f'Streetlamp {part}': 1 for part in ('pedestal', 'pole', 'arm', 'hood', 'luminous panel')}),
        ('Car', {'City car body': 1, 'Car cabin': 1, 'Car roof': 1, 'Car tire': 4}),
        ('Shelter', {'Bus shelter support': 2, 'Bus shelter roof': 1, 'Bus shelter back': 1, 'Bus shelter seat': 1}),
        ('Bench', {'Bench seat': 1, 'Bench back': 1, 'Bench leg': 2}),
    )
    for kind, names in groups:
        if base in names:
            return kind, index // names[base]
    return None


def clean(objects, bounds, footprints, excluded):
    groups = defaultdict(list)
    for obj in objects:
        key = assembly(obj.name)
        if key:
            groups[key].append(obj)
    removed, kept, reasons = set(), [], []
    # Existing removals apply to the complete assembly, never leaving orphan legs.
    priority = {'Tree': 0, 'Planter': 1, 'Lamp': 2, 'Car': 3, 'Shelter': 4, 'Bench': 5}
    for key, parts in sorted(groups.items(), key=lambda row: (priority[row[0][0]], row[0][1])):
        boxes = [bounds(p) for p in parts]
        envelope = tuple((min(b[i][0] for b in boxes), max(b[i][1] for b in boxes)) for i in range(3))
        reason = None
        if any(p.name in excluded for p in parts):
            reason = 'already removed assembly'
        elif any(all(envelope[i][1] > f[i][0] - .25 and envelope[i][0] < f[i][1] + .25 for i in range(2)) for f in footprints):
            reason = 'building footprint'
        else:
            for other, box in kept:
                if all(envelope[i][1] > box[i][0] - .35 and envelope[i][0] < box[i][1] + .35 for i in range(3)):
                    reason = f'intersects {other[0]} {other[1]}'
                    break
        if reason:
            removed.update(p.name for p in parts)
            reasons.append({'assembly': list(key), 'reason': reason, 'parts': [p.name for p in parts]})
        else:
            kept.append((key, envelope))
    return removed, {'kept_assemblies': len(kept), 'removed_assemblies': reasons,
                     'remaining_intersections': sum(all(a[i][1] > b[i][0] and a[i][0] < b[i][1] for i in range(3))
                         for index, (_, a) in enumerate(kept) for _, b in kept[index+1:])}

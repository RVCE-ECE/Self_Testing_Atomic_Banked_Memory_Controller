import json, re
from pathlib import Path
log=Path('reports/synthesis.log').read_text()
areas=re.findall(r'Chip area for (?:top module|module) .*?:\s*([\d.]+)',log)
if not areas: raise SystemExit('No mapped cell area found')
a=float(areas[-1]); tile=161*111.52
net=json.loads(Path('build/synth/memory_mapped.json').read_text())
cells=net['modules']['tt_um_vinay_mem_access']['cells']
ff=sum('df' in c['type'].lower() for c in cells.values())
result={'mapped_area_um2':a,'tile_width_um':161,'tile_height_um':111.52,
        'tile_area_um2':tile,'cell_fraction_of_die':a/tile,
        'cell_count':len(cells),'flip_flops':ff,'physical_fit_proven':False}
Path('reports/area.json').write_text(json.dumps(result,indent=2)+'\n')
text=(f'Mapped standard-cell area: {a:.2f} um^2\n'
      f'SKY130 1x1 tile footprint: 161 x 111.52 = {tile:.2f} um^2\n'
      f'Cell area / entire tile footprint: {100*a/tile:.1f}%\n'
      f'Mapped cells: {len(cells)}; flip-flops: {ff}\n'
      'Area estimate only; routing, timing and shuttle prechecks must pass.\n')
Path('reports/area.txt').write_text(text);print(text)
if a>=tile: raise SystemExit('FAIL: mapped cells exceed one tile')

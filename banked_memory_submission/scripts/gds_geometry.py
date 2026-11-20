"""Run with KLayout's Python engine to verify final GDS dimensions."""
import json
import os
from pathlib import Path
import pya
layout=pya.Layout()
layout.read(os.environ['LAYOUT_GDS'])
cell=layout.cell('tt_um_vinay_mem_access')
if cell is None: raise RuntimeError('Expected top cell is absent from GDS')
b=cell.bbox();u=layout.dbu
bounds=[b.left*u,b.bottom*u,b.right*u,b.top*u]
passed=(bounds[0]>=-0.001 and bounds[1]>=-0.001 and
        bounds[2]<=161.001 and bounds[3]<=111.521)
result={'top_cell':cell.name,'dbu_um':u,'bounds_um':bounds,
        'width_um':b.width()*u,'height_um':b.height()*u,
        'tile_bounds_um':[0,0,161,111.52],'all_geometry_within_tile':passed}
Path('/work/reports/gds_geometry.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result))
if not passed: raise RuntimeError('GDS geometry extends beyond the one-tile boundary')

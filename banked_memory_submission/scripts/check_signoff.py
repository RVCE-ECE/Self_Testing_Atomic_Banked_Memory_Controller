"""Strict standalone check: completion alone does not mean electrical closure."""
import hashlib
import argparse
import csv
import json
from pathlib import Path
import re

parser=argparse.ArgumentParser()
parser.add_argument('--run-dir',default='build/openlane/banked_memory')
args=parser.parse_args()
run=Path(args.run_dir)
failures=[]
manifest=Path('reports/active_flow/input_hashes.json')
input_hashes={}
if not manifest.exists(): failures.append('missing physical-build input hashes')
else:
    input_hashes=json.loads(manifest.read_text())
    for name,digest in input_hashes.items():
        p=Path(name)
        if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest()!=digest:
            failures.append(f'physical-build input changed: {name}')

metrics=run/'reports/metrics.csv'
if not metrics.exists(): raise SystemExit('FAIL: final metrics do not exist')
r=next(csv.DictReader(metrics.open()))
expected_bounds=[0.,0.,161.,111.52]
config=json.loads(Path('config.json').read_text())
if [float(v) for v in config['DIE_AREA'].split()]!=expected_bounds:
    failures.append('configured die is not the SKY130 1x1 tile')
physical_def=run/'results/final/def/tt_um_vinay_mem_access.def'
if not physical_def.exists(): failures.append('final DEF missing')
else:
    dt=physical_def.read_text()
    units=re.search(r'UNITS DISTANCE MICRONS (\d+)',dt)
    bounds=re.search(r'DIEAREA \( ([-\d]+) ([-\d]+) \) \( ([-\d]+) ([-\d]+) \)',dt)
    if not units or not bounds: failures.append('cannot parse final DEF die bounds')
    elif [float(x)/int(units.group(1)) for x in bounds.groups()]!=expected_bounds:
        failures.append('final DEF die exceeds or differs from the one-tile target')
if abs(float(r.get('DIEAREA_mm^2','-1'))-0.01795472)>1e-8:
    failures.append('physical metrics do not match the one-tile die area')
if r.get('flow_status')!='flow completed': failures.append('flow not completed')
for k in ['tritonRoute_violations','Magic_violations','lvs_total_errors',
          'pin_antenna_violations','net_antenna_violations']:
    if r.get(k)!='0': failures.append(f'{k}={r.get(k,"missing")}')
summaries=list((run/'reports/signoff').glob('*mca/*.summary.rpt'))
checks=list((run/'reports/signoff').glob('*mca/*.checks.rpt'))
if len(summaries)<3 or len(checks)<3:
    failures.append('missing min/nom/max extraction-corner multicorner STA reports')
slacks={}
for p in summaries:
    vals=[float(v) for v in re.findall(r'worst slack\s+(-?[\d.]+)',p.read_text())]
    slacks[str(p.relative_to(run))]=vals
    if len(vals)!=2 or min(vals)<0: failures.append(f'{p.name}: setup/hold slack {vals}')
electrical={}
for p in checks:
    text=p.read_text()
    counts={name:[int(v) for v in re.findall(r'max '+name+r' violation count\s+(\d+)',text)]
            for name in ('slew','fanout','cap')}
    electrical[str(p.relative_to(run))]=counts
    for name,vals in counts.items():
        if not vals or any(vals): failures.append(f'{p.parent.name}/{p.name}: {name}={vals}')
gds=run/'results/final/gds/tt_um_vinay_mem_access.gds'
if not gds.is_file() or gds.stat().st_size==0: failures.append('GDS missing or empty')
result={'input_hashes':input_hashes,'passed':not failures,'failures':failures,'setup_hold_slacks_ns':slacks,
        'electrical_violation_counts':electrical,'metrics':r}
Path('reports/signoff.json').write_text(json.dumps(result,indent=2)+'\n')
print('PASS: routing, Magic DRC, LVS, antenna, setup/hold and slew/fanout/cap checks' if not failures
      else 'FAIL:\n'+'\n'.join(failures))
raise SystemExit(bool(failures))

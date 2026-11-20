"""Print the actual OpenLane metrics; never interpret missing values as passing."""
import csv
from pathlib import Path
p=Path('build/openlane/banked_memory/reports/metrics.csv')
if not p.exists(): raise SystemExit('No final OpenLane metrics yet; inspect reports/physical.log')
r=next(csv.DictReader(p.open()))
keys=['flow_status','total_runtime','DIEAREA_mm^2','CoreArea_um^2',
      'synth_cell_count','Final_Util','tritonRoute_violations','Magic_violations',
      'klayout_violations','lvs_total_errors','pin_antenna_violations',
      'net_antenna_violations','spef_wns','spef_tns','critical_path_ns',
      'CLOCK_PERIOD']
for k in keys: print(f'{k}: {r.get(k,"unavailable")}')
print('Missing or -1 checks are not passes. Consult full reports and shuttle prechecks.')

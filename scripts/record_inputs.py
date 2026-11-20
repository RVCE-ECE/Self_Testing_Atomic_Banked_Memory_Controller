"""Record exact physical inputs before running the local flow."""
import hashlib,json
from pathlib import Path
paths=[Path('config.json'),*Path('src').glob('*.v'),
       *Path('flow').glob('*.tcl'),
       Path('flow/tt_block_1x1_pg.def'),Path('scripts/physical.sh')]
hashes={str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(paths)}
Path('reports/active_flow/input_hashes.json').write_text(json.dumps(hashes,indent=2)+'\n')

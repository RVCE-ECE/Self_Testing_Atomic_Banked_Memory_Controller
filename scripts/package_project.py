"""Package the current verified sources and local physical evidence."""
from pathlib import Path
import hashlib,json,subprocess,zipfile

root=Path(__file__).resolve().parent.parent
subprocess.run(['python3','scripts/check_signoff.py'],cwd=root,check=True)
for name in ('gate_results.xml','rtl_results.xml'):
    subprocess.run(['python3','scripts/assert_test_results.py',f'reports/{name}'],cwd=root,check=True)
assert json.loads((root/'reports/gds_geometry.json').read_text()).get('all_geometry_within_tile',False), 'GDS boundary not verified'
assert '3/3 atomic datapath mutations detected' in (root/'reports/mutation_test.log').read_text()
assert "8'hb5" in (root/'src/tt_um_vinay_mem_access.v').read_text(), 'unexpected architecture ID'
paths=set()
for name in ('README.md','Makefile','LICENSE','info.yaml','config.json','.gitignore'):
    if (root/name).is_file(): paths.add(Path(name))
for directory in ('src','docs','flow','scripts','.github'):
    paths.update(p.relative_to(root) for p in (root/directory).rglob('*') if p.is_file() and '__pycache__' not in p.parts)
for p in (root/'test').iterdir():
    if p.is_file() and (p.suffix in ('.sv','.v','.py','.txt') or p.name=='Makefile'): paths.add(p.relative_to(root))
for p in (root/'reports').rglob('*'):
    rel=p.relative_to(root/'reports')
    if p.is_file() and len(rel.parts)==1 and rel.name!='final_manifest.json':paths.add(p.relative_to(root))
paths.update(p.relative_to(root) for p in (root/'reports/active_flow').rglob('*') if p.is_file())
for directory in ('results/final','reports/signoff'):
    paths.update(p.relative_to(root) for p in (root/'build/openlane/banked_memory'/directory).rglob('*') if p.is_file())
for name in ('build/test/memory_demo.vcd','scripts/measure_area.tcl','build/openlane/banked_memory/reports/metrics.csv'):
    if (root/name).is_file():paths.add(Path(name))
manifest={'project':'Self-testing atomic three-client banked memory controller with fair arbitration','architecture_id':'0xb5','features':['atomic fetch-add','independent old-value checker','shared-counter final readback','fair arbitration','response backpressure'],'word_width_bits':4,'clients':3,'banks':2,'words_per_bank':4,'top':'tt_um_vinay_mem_access','shuttle':'TTSKY26e','tiles':'1x1','local_signoff_passed':True,'gds_geometry_within_tile':True,'official_shuttle_ci_run':False,'hashes':{str(p):hashlib.sha256((root/p).read_bytes()).hexdigest() for p in sorted(paths)}}
(root/'reports/final_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n');paths.add(Path('reports/final_manifest.json'))
output=root/'deliverables/banked_memory_single_tile.zip'
with zipfile.ZipFile(output,'w',zipfile.ZIP_DEFLATED) as z:
    for p in sorted(paths):z.write(root/p,Path('banked_memory_project')/p)
with zipfile.ZipFile(output) as z:
    assert z.testzip() is None
    for p in paths:assert z.read(str(Path('banked_memory_project')/p))==(root/p).read_bytes()
print(f'PASS: {len(paths)} files, verified archive {output} ({output.stat().st_size} bytes)')

# Clean repository upload: no local history, generated reports or gate netlist.
source_paths={p for p in paths if p.parts[0] in
              ('src','docs','flow','scripts','.github') or
              str(p) in ('README.md','Makefile','LICENSE','info.yaml','config.json','.gitignore') or
              (p.parts[0]=='test' and p.name!='gate_level_netlist.v')}
source_output=root/'deliverables/banked_memory_github_source.zip'
with zipfile.ZipFile(source_output,'w',zipfile.ZIP_DEFLATED) as z:
    for p in sorted(source_paths):z.write(root/p,Path('banked_memory_project')/p)
with zipfile.ZipFile(source_output) as z:
    assert z.testzip() is None
    for p in source_paths:assert z.read(str(Path('banked_memory_project')/p))==(root/p).read_bytes()
print(f'PASS: {len(source_paths)} source files, verified GitHub archive {source_output} ({source_output.stat().st_size} bytes)')

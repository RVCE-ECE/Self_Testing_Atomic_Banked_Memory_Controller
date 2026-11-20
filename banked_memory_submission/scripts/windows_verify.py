from pathlib import Path
import subprocess, json, hashlib, re, os, shutil

ROOT=Path(__file__).resolve().parent.parent
IVERILOG=os.environ.get('IVERILOG') or shutil.which('iverilog') or r'C:\iverilog\bin\iverilog.exe'
VVP=os.environ.get('VVP') or shutil.which('vvp') or r'C:\iverilog\bin\vvp.exe'
REPORTS=ROOT/'reports'
REPORTS.mkdir(exist_ok=True)
(ROOT/'build/test').mkdir(parents=True,exist_ok=True)
results={}
def run(name, top, sources, expected):
    output=ROOT/'build/test'/f'{name}.vvp'
    compiled=subprocess.run([IVERILOG,'-g2005','-s',top,'-o',str(output),*[str(x) for x in sources]],capture_output=True,text=True)
    if compiled.returncode: raise RuntimeError(compiled.stderr)
    sim=subprocess.run([VVP,str(output)],cwd=ROOT,capture_output=True,text=True)
    (REPORTS/f'{name}.log').write_text(sim.stdout+sim.stderr)
    if sim.returncode or expected not in sim.stdout:raise RuntimeError(name+': '+sim.stdout+sim.stderr)
    results[name]='PASS'
    print(name+': PASS')

# Preserve all assertions and stimulus while removing syntax unavailable in 0.9.7.
engine=(ROOT/'test/tb_engine.sv').read_text()
engine=re.sub(r'\$fatal\(1,(.*?)\);',r'begin $display("FAIL: "); $display(\1); $finish; end',engine,flags=re.S)
ports='clk rst_n enable serial_mode clear_stats req_valid req_write req_atomic req_addr req_data req_ready rsp_ready rsp_valid rsp_data accepted_count response_count conflict_count stall_count dual_count'.split()
engine=engine.replace('dut(.*);','dut('+','.join(f'.{p}({p})' for p in ports)+');')
engine=engine.replace('function integer sat(input integer x);','function integer sat; input integer x;')
engine=engine.replace('integer cycles=0,i,j,n,b,count,seed=2626;','integer cycles=0,i,j,n,b,count,x,seed=2626;')
engine=engine.replace('for(integer x=0;','for(x=0;')
core=ROOT/'src/banked_memory.v'
rtl=[core,ROOT/'src/memory_selftest.v',ROOT/'src/tt_um_vinay_mem_access.v']
for width in (4,8):
    tb=ROOT/'build/test'/f'tb_engine{width}_compat.v'
    tb.write_text(engine.replace('parameter W=8;',f'parameter W={width};'))
    run(f'engine{width}_fresh','tb_engine',[core,tb],f'PASS: width={width}')
demo=(ROOT/'test/tb_demo.sv').read_text()
demo=re.sub(r'\$fatal\(1,(.*?)\);',r'begin $display("FAIL: "); $display(\1); $finish; end',demo,flags=re.S)
demo_path=ROOT/'build/test/tb_demo_compat.v';demo_path.write_text(demo)
run('demo_fresh','tb_demo',rtl+[demo_path],'PASS: all traffic')
run('pin_checks_fresh','tb_report',rtl+[ROOT/'test/tb_report.v'],'PASS: report pin checks')
original=core.read_text()
old='memory[req_addr[3*i+:3]]+req_data[DATA_WIDTH*i+:DATA_WIDTH]'
mutants={
 'lost_atomic_update':(old,'memory[req_addr[3*i+:3]]'),
 'double_atomic_update':(old,'memory[req_addr[3*i+:3]]+(req_data[DATA_WIDTH*i+:DATA_WIDTH]<<1)'),
 'returns_new_instead_of_old':('(req_write[i] && !req_atomic[i])?', 'req_atomic[i]?(memory[req_addr[3*i+:3]]+req_data[DATA_WIDTH*i+:DATA_WIDTH]):(req_write[i] && !req_atomic[i])?')}
for name,(before,after) in mutants.items():
    assert original.count(before)==1
    mutant=ROOT/'build/test'/f'{name}.v';mutant.write_text(original.replace(before,after))
    run(name,'tb_demo',[mutant,*rtl[1:],demo_path],'errors=01 status=67')


(REPORTS/"windows_verification_summary.json").write_text(json.dumps({"fresh_checks":results},indent=2))
print("PASS: all Windows Icarus checks")

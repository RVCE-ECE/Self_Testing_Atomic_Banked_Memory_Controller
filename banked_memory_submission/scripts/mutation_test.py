"""Prove the on-chip checker detects representative atomic datapath defects.

Mutants are temporary simulation sources. The actual RTL is never modified.
"""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parent.parent
core = (root / 'src/banked_memory.v').read_text()
old_sum = 'memory[req_addr[3*i+:3]]+req_data[DATA_WIDTH*i+:DATA_WIDTH]'
old_return = '(req_write[i] && !req_atomic[i])?'
mutations = {
    'lost_atomic_update': (old_sum, 'memory[req_addr[3*i+:3]]'),
    'double_atomic_update': (old_sum, 'memory[req_addr[3*i+:3]]+(req_data[DATA_WIDTH*i+:DATA_WIDTH]<<1)'),
    'returns_new_instead_of_old': (
        old_return,
        'req_atomic[i]?(memory[req_addr[3*i+:3]]+req_data[DATA_WIDTH*i+:DATA_WIDTH]):(req_write[i] && !req_atomic[i])?'),
}
lines = []
for name, (before, after) in mutations.items():
    assert core.count(before) == 1, f'mutation anchor changed: {name}'
    with tempfile.TemporaryDirectory(prefix='atomic_mutation_') as temporary:
        work = Path(temporary)
        (work / 'build/test').mkdir(parents=True)
        source = work / 'banked_memory.v'
        source.write_text(core.replace(before, after))
        executable = work / 'mutant.vvp'
        subprocess.run([
            'iverilog', '-g2012', '-s', 'tb_demo', '-o', str(executable), str(source),
            str(root / 'src/memory_selftest.v'), str(root / 'src/tt_um_vinay_mem_access.v'),
            str(root / 'test/tb_demo.sv'),
        ], check=True, capture_output=True, text=True)
        run = subprocess.run(['vvp', str(executable)], cwd=work, capture_output=True, text=True)
        # Require a completed run with a data mismatch, rather than accepting
        # an unrelated simulation error or compile failure as fault detection.
        assert run.returncode != 0 and 'errors=01 status=67' in run.stdout, (name, run.stdout, run.stderr)
        lines.append(f'PASS: on-chip checker detected {name}; completed with data-mismatch flag')
lines.append(f'PASS: {len(mutations)}/{len(mutations)} atomic datapath mutations detected')
report = '\n'.join(lines) + '\n'
(root / 'reports/mutation_test.log').write_text(report)
print(report, end='')

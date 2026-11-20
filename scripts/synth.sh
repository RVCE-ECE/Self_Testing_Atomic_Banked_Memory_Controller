#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$PROJECT_ROOT"
mkdir -p build/synth reports
cat > build/synth/run.ys <<EOF
read_liberty -lib "$LIBERTY"
read_verilog src/banked_memory.v src/memory_selftest.v src/tt_um_vinay_mem_access.v
hierarchy -check -top tt_um_vinay_mem_access
synth -top tt_um_vinay_mem_access -flatten
check -assert
dfflibmap -liberty "$LIBERTY"
abc -liberty "$LIBERTY"
clean
setundef -zero
hilomap -hicell sky130_fd_sc_hd__conb_1 HI -locell sky130_fd_sc_hd__conb_1 LO
clean
check -assert
stat -liberty "$LIBERTY"
write_verilog -noattr -noexpr build/synth/memory_mapped.v
write_json build/synth/memory_mapped.json
EOF
yosys -l reports/synthesis.log build/synth/run.ys
python3 scripts/area_report.py

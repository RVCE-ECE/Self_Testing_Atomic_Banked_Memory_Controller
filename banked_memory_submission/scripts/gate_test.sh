#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$PROJECT_ROOT"
physical_netlist=build/openlane/banked_memory/results/final/verilog/gl/tt_um_vinay_mem_access.v
power=yes
if [[ -n "${1:-}" ]]; then
  physical_netlist="$1"
  [[ -f "$physical_netlist" ]] || { echo "Netlist missing: $physical_netlist" >&2; exit 1; }
  cp "$physical_netlist" test/gate_level_netlist.v
  echo "Testing explicitly selected powered physical netlist: $physical_netlist"
elif [[ -f "$physical_netlist" ]] && grep -q 'Flow complete' reports/physical.log; then
  python3 scripts/check_signoff.py
  cp "$physical_netlist" test/gate_level_netlist.v
  echo "Testing completed physical netlist: $physical_netlist"
else
  bash scripts/synth.sh
  cp build/synth/memory_mapped.v test/gate_level_netlist.v
  power=no
  echo 'Testing synthesis-mapped netlist (physical flow not complete).'
fi
make -C test GATES=yes POWER_PORTS="$power" PDK_ROOT="$(dirname "$PDK_PATH")" \
  2>&1 | tee reports/gate_test.log

python3 scripts/assert_test_results.py test/results.xml

cp test/results.xml reports/gate_results.xml

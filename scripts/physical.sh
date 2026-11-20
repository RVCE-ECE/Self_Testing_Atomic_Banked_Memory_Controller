#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$PROJECT_ROOT"
mkdir -p build/openlane reports
# Save the exact local repair scripts with the run for reproducibility.
mkdir -p reports/active_flow
cp config.json flow/*.tcl flow/tt_block_1x1_pg.def reports/active_flow/
python3 scripts/record_inputs.py
printf '%s\n' "full build, -overwrite" > reports/active_flow/invocation.txt
# Local one-tile feasibility build with official SKY130 pin template.
# The TTSKY26e action remains the authoritative shuttle integration check.
docker run --rm --network none --user "$(id -u):$(id -g)" \
  -e PDK_ROOT=/pdk -e PDK=sky130A -e STD_CELL_LIBRARY=sky130_fd_sc_hd \
  -v "$PROJECT_ROOT:/work" -v "$(dirname "$PDK_PATH"):/pdk:ro" \
  -v "$PROJECT_ROOT/flow/groute.tcl:/openlane/scripts/openroad/groute.tcl:ro" \
  -v "$PROJECT_ROOT/flow/cts.tcl:/openlane/scripts/openroad/cts.tcl:ro" \
  -w /openlane --entrypoint /bin/bash "$OPENLANE_IMAGE" \
  -lc './flow.tcl -design /work -config_file /work/config.json -run_path /work/build/openlane -tag banked_memory -overwrite' \
  2>&1 | tee reports/physical.log
python3 scripts/check_signoff.py

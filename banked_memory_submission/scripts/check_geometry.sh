#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$PROJECT_ROOT"
gds=build/openlane/banked_memory/results/final/gds/tt_um_vinay_mem_access.gds
docker run --rm --network none --user "$(id -u):$(id -g)" \
  -e "LAYOUT_GDS=/work/$gds" -v "$PROJECT_ROOT:/work" \
  --entrypoint bash "$OPENLANE_IMAGE" \
  -lc 'klayout -b -r /work/scripts/gds_geometry.py'

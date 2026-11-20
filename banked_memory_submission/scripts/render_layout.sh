#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$PROJECT_ROOT"
gds="${1:-build/openlane/banked_memory/results/final/gds/tt_um_vinay_mem_access.gds}"
[[ -f "$gds" ]] || { echo "GDS not found: $gds" >&2; exit 1; }
docker run --rm --network none --user "$(id -u):$(id -g)" \
  -e QT_QPA_PLATFORM=offscreen -e "LAYOUT_GDS=/work/$gds" \
  -v "$PROJECT_ROOT:/work" -v "$(dirname "$PDK_PATH"):/pdk:ro" \
  --entrypoint bash "$OPENLANE_IMAGE" \
  -lc 'klayout -z -r /work/scripts/render_layout.py'

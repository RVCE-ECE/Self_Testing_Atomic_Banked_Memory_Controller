#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$PROJECT_ROOT"
python3 scripts/check_signoff.py
docker run --rm --network none --user "$(id -u):$(id -g)" \
 -v "$PROJECT_ROOT:/work" -w /work --entrypoint bash "$OPENLANE_IMAGE" \
 -lc 'openroad -exit /work/scripts/measure_area.tcl' | tee reports/routed_area.txt

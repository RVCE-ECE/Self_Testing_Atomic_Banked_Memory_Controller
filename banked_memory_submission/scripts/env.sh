#!/usr/bin/env bash
# Source from project scripts. Override these variables to use another installation.
PROJECT_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
if [[ -z "${PDK_PATH:-}" ]]; then
  for candidate in "$HOME"/.ciel/ciel/sky130/versions/*/sky130A "$HOME"/.volare/sky130/versions/*/sky130A; do
    if [[ -f "$candidate/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib" ]]; then
      PDK_PATH=$candidate
      break
    fi
  done
fi
: "${PDK_PATH:?Set PDK_PATH to a complete sky130A PDK directory}"
export PDK_PATH
export LIBERTY="${LIBERTY:-$PDK_PATH/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib}"
export OPENLANE_IMAGE="${OPENLANE_IMAGE:-ghcr.io/the-openroad-project/openlane:ff5509f65b17bfa4068d5336495ab1718987ff69-amd64}"

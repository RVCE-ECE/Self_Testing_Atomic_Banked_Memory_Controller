# Self testing atomic banked memory controller

Tiny Tapeout TTSKY26e project by **Vinay A, Vineet V Havanur , Tejas S Math , Surya Radha Balaji and Dr.Shylashree N, RV College of Engineering**.
Top module: `tt_um_vinay_mem_access`. Allocation: **one 1x1 tile**.
Target clock: **10 MHz**. Architecture ID: `0xb5`.

Three on-chip clients share two banks of four 4-bit words. Independent round-robin
arbitration resolves contention, atomic fetch-and-add prevents lost counter
updates, and ready/valid flow control preserves requests and responses during
stalls. The traffic generators, memory, controller and checker are synthesized
inside the tile. The reusable native core also supports and is tested at 8 bits.

## Repository structure

```text
.github/workflows/    test.yaml, gds.yaml, docs.yaml
src/                 Three synthesizable RTL files and shuttle config.json
test/                Native scoreboards, pin regression and demo testbench
docs/                Project datasheet, architecture and submission checklist
scripts/             Verification, packaging and optional local physical helpers
flow/                Optional local OpenLane scripts and pin template
info.yaml            Authors, top module, source files, tile allocation and pins
README.md            Project overview and instructions
LICENSE              Project license and attribution
Makefile             Linux verification and optional physical build commands
config.json          Optional local OpenLane build configuration
```

The required Tiny Tapeout structure follows
[the official SKY130 Verilog template](https://github.com/TinyTapeout/ttsky-verilog-template).
Additional scripts support verification and reproduce the earlier local build.
Generated build products, GDS, netlists, reports, caches and legacy experiments
are kept outside this clean submission folder. They are not needed in GitHub:
the `gds` workflow generates a fresh official build from `src/` and `info.yaml`.

## How to use

Assert active-low reset for at least two rising clock edges, set `ena=1`, then
release reset with command valid low. The circuit runs autonomously. Normal
completion produces `uo_out=0xa7` after 189 enabled clocks, with 192 accepted
requests and 192 consumed responses. The serialized comparison takes 220 clocks.
Each run includes 24 atomic increments to a shared 4-bit counter, whose final
value is 8 because arithmetic wraps modulo 16. A negative diagnostic must report
`0x67` with the mismatch flag set. See [pin protocol](docs/info.md) and
[architecture](docs/architecture.md).

## Verification

Linux or GitHub Actions:

```sh
pip install -r test/requirements.txt
make lint test
make demo
```

`test.yaml` installs its Linux simulators in GitHub Actions. Windows users can
run the bundled Icarus compatibility harness without installing Verilator:

```powershell
python scripts/windows_verify.py
```

The Windows harness supports the installed Icarus 0.9.7 by generating temporary
Verilog-2005-compatible testbenches under `build/test`. It preserves all native
scoreboard assertions and runs 24,000 randomized cycles per width, an autonomous
demo, pin checks and three atomic mutation checks. The RTL files are unchanged.
Python is required; override `IVERILOG` and `VVP` if the tools are not on PATH or
installed under `C:/iverilog/bin`. See [test instructions](test/README.md).

## GitHub and college submission

Upload the **contents of this folder** at the repository root, including the
hidden `.github` directory. `info.yaml` must be at the root, not inside another
folder. Start in your personal public repository. Wait for all three workflows
**test**, **gds** and **docs** to pass. The gds workflow includes precheck and
routed gate simulation. A local simulation pass does not replace hosted jobs.

Then import the repository into **RVCE-ECE**, add the college About description,
and set repository Settings > Pages > Source to **GitHub Actions**. Verify all
three workflows there too. Use the Code-tab repository URL for the shuttle and
choose **Submit a new revision**. The supplied college instructions specify the
designated purchasing account, one tile and no PCB option. Account selection,
purchase, publication, hosted job execution and actual submission are separate
manual steps. See [submission checklist](docs/submission_checklist.md).

## Local physical evidence

The verified original project is preserved in the sibling `banked_memory` folder.
Its GDS is at
`build/openlane/banked_memory/results/final/gds/tt_um_vinay_mem_access.gds`.
The original local evidence records a 161 x 111.52 um die, zero reported local
routing/Magic/LVS/antenna errors and positive checked setup and hold slacks.
Official hosted TTSKY26e jobs have not been run as part of preparing this folder.

## Credits

This project was executed by Vinay A , Vineet V Havanur, Surya Radha Balaji , Tejas S Math and Shylashree N from RVCE. We sincerely
acknowledge CoE-ICAS and the Department of ECE, RVCE, for the resources. Special
thanks to Dr. H V Ravish Aradhya (HoD, ECE), Dr. K. R. Usha Rani (Associate Dean,
PG), Dr. K. S. Geetha (Vice Principal), and Dr. K. N. Subramanya (Principal).

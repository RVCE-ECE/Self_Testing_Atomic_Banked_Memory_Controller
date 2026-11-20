# Test instructions

The native `tb_engine.sv` testbench independently models all eight memory words,
arbitration, response slots and telemetry at both 4-bit and 8-bit widths.
`test_memory.py` is the common cocotb pin suite for RTL and routed gate netlists.
`tb_demo.sv` runs the autonomous clock/reset demonstration.

On Linux run `pip install -r test/requirements.txt`, then `make lint test` and
`make demo` from the repository root. Verilator is used only for strict lint;
Icarus executes the HDL simulations. The GitHub test job installs these tools.

On Windows run `python scripts/windows_verify.py` from the root. The runner
supports Icarus 0.9.7 with generated testbench compatibility copies. Logs and the
verification summary are written under `reports/`. This does not run the
cocotb gate suite or regenerate GDS. For gate simulation use the `gds` workflow
or the documented Linux PDK build environment.

`GATES=yes` selects the routed gate netlist supplied by Tiny Tapeout's gl_test
action. The PDK provides the powered standard-cell models. Native RTL tests do
not need the PDK. Generated files are ignored by Git.

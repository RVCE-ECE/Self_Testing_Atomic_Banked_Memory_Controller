SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
export CCACHE_DISABLE := 1
TOP := tt_um_vinay_mem_access
RTL := src/banked_memory.v src/memory_selftest.v src/tt_um_vinay_mem_access.v
.PHONY: all lint test demo synth physical gate clean
all: lint test
lint:
	verilator --lint-only --Wall --top-module $(TOP) $(RTL)
test:
	mkdir -p reports build/test
	iverilog -g2012 -s tb_engine -o build/test/tb_engine src/banked_memory.v test/tb_engine.sv
	vvp build/test/tb_engine | tee reports/engine8_test.log
	iverilog -g2012 -s tb_engine -Ptb_engine.W=4 -o build/test/tb_engine4 src/banked_memory.v test/tb_engine.sv
	vvp build/test/tb_engine4 | tee reports/engine_test.log
	$(MAKE) -C test
	python3 scripts/assert_test_results.py test/results.xml
	cp test/results.xml reports/rtl_results.xml
	python3 scripts/mutation_test.py
demo:
	mkdir -p build/test reports
	iverilog -g2012 -s tb_demo -o build/test/tb_demo $(RTL) test/tb_demo.sv
	vvp build/test/tb_demo | tee reports/demo.log
synth:
	bash scripts/synth.sh
physical: synth
	bash scripts/physical.sh
gate:
	bash scripts/gate_test.sh
clean:
	rm -rf build

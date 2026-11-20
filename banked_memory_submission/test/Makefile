SIM ?= icarus
TOPLEVEL_LANG := verilog
SRC_DIR := $(abspath ../src)
PROJECT_SOURCES := banked_memory.v memory_selftest.v tt_um_vinay_mem_access.v
ifneq ($(GATES),yes)
SIM_BUILD := sim_build/rtl
VERILOG_SOURCES := $(addprefix $(SRC_DIR)/,$(PROJECT_SOURCES))
else
SIM_BUILD := sim_build/gl
COMPILE_ARGS += -DGL_TEST -DFUNCTIONAL -DSIM -DUNIT_DELAY=\#1
ifeq ($(POWER_PORTS),no)
COMPILE_ARGS += -DGL_NOPWR
else
COMPILE_ARGS += -DUSE_POWER_PINS
endif
VERILOG_SOURCES += $(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/verilog/primitives.v
VERILOG_SOURCES += $(PDK_ROOT)/sky130A/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v
VERILOG_SOURCES += $(abspath gate_level_netlist.v)
endif
VERILOG_SOURCES += $(abspath tb.v)
TOPLEVEL := tb
COCOTB_TEST_MODULES := test_memory
include $(shell cocotb-config --makefiles)/Makefile.sim

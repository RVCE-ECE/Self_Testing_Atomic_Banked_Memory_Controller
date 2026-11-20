# Copyright 2020-2022 Efabless Corporation
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
source $::env(SCRIPTS_DIR)/openroad/common/io.tcl
read -lib_fastest $::env(RSZ_LIB_FASTEST) -lib_typical $::env(RSZ_LIB) -lib_slowest $::env(RSZ_LIB_SLOWEST)

set_propagated_clock [all_clocks]

if { $::env(GRT_REPAIR_ANTENNAS) } {
    set_placement_padding -masters $::env(DIODE_CELL) -left $::env(DIODE_PADDING)
}

source $::env(SCRIPTS_DIR)/openroad/common/set_routing_layers.tcl

set_macro_extension $::env(GRT_MACRO_EXTENSION)

source $::env(SCRIPTS_DIR)/openroad/common/set_layer_adjustments.tcl

set arg_list [list]
lappend arg_list -congestion_iterations $::env(GRT_OVERFLOW_ITERS)
lappend arg_list -verbose
lappend arg_list -congestion_report_file $::env(GRT_CONGESTION_REPORT_FILE)
if { $::env(GRT_ALLOW_CONGESTION) == 1 } {
    lappend arg_list -allow_congestion
}
puts $arg_list
# Antenna loads are repaired in a fresh OpenROAD process. This avoids the old
# incremental router's stale-net repair loop while retaining all electrical limits.
if { [info exists ::env(MEM_POST_ANTENNA)] } {
    source $::env(SCRIPTS_DIR)/openroad/common/set_rc.tcl
    if { [info exists ::env(DONT_USE_CELLS)] } {set_dont_use $::env(DONT_USE_CELLS)}
    estimate_parasitics -placement
    source /work/flow/data_fanout.tcl
    source /work/flow/size_drivers.tcl
    detailed_placement
    check_placement
    # A fresh router starts its diode numbering at one. Preserve the old
    # protection cells under unique names before any new diode insertion.
    foreach inst [[ord::get_db_block] getInsts] {
        if {[string match "ANTENNA_*" [$inst getName]]} {$inst rename "protected_$::env(MEM_POST_ANTENNA)_[$inst getName]"}
    }
}
global_route {*}$arg_list

if { $::env(GRT_REPAIR_ANTENNAS) } {
    repair_antennas "$::env(DIODE_CELL)" -iterations $::env(GRT_ANT_ITERS) -ratio_margin $::env(GRT_ANT_MARGIN)
    check_placement
}

# Bounded fresh-process passes repair added diode loading without entering the
# legacy incremental-resizer loop. Stop early once routed electrical checks pass.
source $::env(SCRIPTS_DIR)/openroad/common/set_rc.tcl
estimate_parasitics -global_routing
set electrical_report "$::env(TMP_DIR)/post_antenna_electrical.rpt"
report_check_types -max_slew -max_cap -max_fanout -violators > $electrical_report
set electrical_text [exec cat $electrical_report]
puts $electrical_text
set repair_pass 0
if {[info exists ::env(MEM_POST_ANTENNA)]} {set repair_pass $::env(MEM_POST_ANTENNA)}
if {$repair_pass==0 || ($repair_pass<4 && [string match "*VIOLATED*" $electrical_text])} {
    set checkpoint "$::env(TMP_DIR)/post_antenna.odb"
    write_db $checkpoint
    set ::env(CURRENT_ODB) $checkpoint
    set ::env(MEM_POST_ANTENNA) [expr {$repair_pass+1}]
    exec openroad -exit -threads 8 /work/flow/groute.tcl >@stdout 2>@stderr
} else {
    write
}

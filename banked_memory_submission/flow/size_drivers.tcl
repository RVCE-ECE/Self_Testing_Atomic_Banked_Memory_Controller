# Use bounded, explicit equivalent-cell sizing. The legacy resizer's automatic
# antenna-loaded repair can loop on diode-only branches; this avoids that loop.
# A temporary tighter slew target supplies margin; final constraints are restored.
set sd_block [ord::get_db_block]
for {set pass 0} {$pass < 2} {incr pass} {
    detailed_placement
    estimate_parasitics -placement
    set_max_transition 0.40 [current_design]
    set report_file "$::env(TMP_DIR)/driver_slew_$pass.rpt"
    report_check_types -max_slew -violators -no_line_splits > $report_file
    set f [open $report_file r]
    set report [exec cat $report_file]
    close $f
    set seen [dict create]
    foreach line [split $report "\n"] {
        if {![regexp {^(\S+)/([^/\s]+)\s+.*VIOLATED} $line all name pin]} {continue}
        if {[dict exists $seen $name]} {continue}
        dict set seen $name 1
        set inst [$sd_block findInst $name]
        if {$inst == "NULL"} {continue}
        set term [$inst findITerm $pin]
        if {$term == "NULL" || [$term getIoType] != "OUTPUT"} {continue}
        set old [[$inst getMaster] getName]
        if {![regexp {^(.*)_([0-9]+)$} $old all family strength]} {continue}
        if {[string match "*clkbuf*" $family]} {continue}
        foreach size {2 4 8 16} {
            if {$size <= $strength} {continue}
            set replacement "${family}_$size"
            if {[[ord::get_db] findMaster $replacement] == "NULL"} {continue}
            puts "SLEW_DRIVER_REPAIR $name $old -> $replacement"
            replace_cell $name $replacement
            break
        }
    }
}
# The next standard STA stage also reloads the unmodified original SDC.
if {[info exists ::env(MAX_TRANSITION_CONSTRAINT)]} {
    set_max_transition $::env(MAX_TRANSITION_CONSTRAINT) [current_design]
} else {
    error "Original transition constraint missing"
}

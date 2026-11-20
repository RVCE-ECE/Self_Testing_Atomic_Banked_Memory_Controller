# Bound data-net load count after diode insertion, splitting only violating nets.
# Logical buffers preserve behavior; final timing/electrical checks remain required.
set df_block [ord::get_db_block]
set df_master [[ord::get_db] findMaster sky130_fd_sc_hd__buf_2]
set df_count 0
set df_diode_spec [split $::env(DIODE_CELL) /]
set df_diode_master [[ord::get_db] findMaster [lindex $df_diode_spec 0]]
set df_diode_pin $::env(DIODE_CELL_PIN)
for {set level 0} {$level < 6} {incr level} {
    set changed 0
    foreach net [$df_block getNets] {
        if {[$net getSigType] != "SIGNAL"} {continue}
        set driver "NULL"
        set loads [list]
        foreach term [$net getITerms] {
            if {[$term getIoType] == "OUTPUT"} {set driver $term}
            if {[$term getIoType] == "INPUT"} {
                lassign [[$term getInst] getLocation] x y
                lappend loads [list [expr {$x+$y}] $term]
            }
        }
        if {$driver == "NULL" || [llength $loads] <= 4} {continue}
        # Repair toward twelve loads while final acceptance remains sixteen:
        # this reserves capacity for protection added after this placement pass.
        if {[llength $loads] <= 12} {continue}
        set loads [lsort -integer -index 0 $loads]
        for {set i 0} {$i < [llength $loads]} {incr i 4} {
            set group [lrange $loads $i [expr {$i+3}]]
            if {[llength $group] <= 1} {continue}
            while {[$df_block findInst "data_fanout_fix_$df_count"] != "NULL"} {incr df_count}
            set inst [odb::dbInst_create $df_block $df_master "data_fanout_fix_$df_count"]
            set branch [odb::dbNet_create $df_block "data_fanout_net_$df_count"]
            [$inst findITerm A] connect $net
            [$inst findITerm X] connect $branch
            set first [lindex [lindex $group 0] 1]
            lassign [[$first getInst] getLocation] x y
            $inst setLocation $x $y
            $inst setPlacementStatus PLACED
            foreach entry $group {
                set term [lindex $entry 1]
                $term disconnect
                $term connect $branch
            }
            # Detailed routing may move a short new branch onto a higher metal
            # than the global guide predicts. Protect every new branch explicitly.
            # Four original loads plus one diode load leave headroom below the configured load limit.
            for {set d 0} {$d < 1} {incr d} {
                set diode [odb::dbInst_create $df_block $df_diode_master "data_branch_diode_${df_count}_$d"]
                [$diode findITerm $df_diode_pin] connect $branch
                $diode setLocation $x $y
                $diode setPlacementStatus PLACED
            }
            incr df_count
            set changed 1
        }
    }
    if {!$changed} {break}
}
puts "Inserted $df_count data fanout buffers"

# Bound physical clock fanout before downstream timing repair.
# Cluster nearby sinks and add non-inverting clock buffers; logical behavior is unchanged.
set cf_block [ord::get_db_block]
set cf_master [[ord::get_db] findMaster sky130_fd_sc_hd__clkbuf_8]
set cf_count 0
for {set level 0} {$level < 6} {incr level} {
    set changed 0
    foreach net [$cf_block getNets] {
        set driver "NULL"
        set loads [list]
        foreach term [$net getITerms] {
            if {[$term getIoType] == "OUTPUT"} {set driver $term}
            if {[$term getIoType] == "INPUT"} {
                lassign [[$term getInst] getLocation] x y
                lappend loads [list [expr {$x + $y}] $term]
            }
        }
        if {$driver == "NULL" || [llength $loads] <= 8} {continue}
        # Library clkbuf cells also implement DATA buffers. Only CTS-owned
        # branches and buffers created from those branches are clock nets.
        set driver_name [[$driver getInst] getName]
        if {![string match "clkbuf_*" $driver_name] && ![string match "clock_fanout_fix_*" $driver_name]} {continue}
        if {![string match "sky130_fd_sc_hd__clkbuf_*" [[[$driver getInst] getMaster] getName]]} {continue}
        set loads [lsort -integer -index 0 $loads]
        for {set i 0} {$i < [llength $loads]} {incr i 4} {
            while {[$cf_block findInst clock_fanout_fix_$cf_count] != "NULL"} {incr cf_count}
            set name clock_fanout_fix_$cf_count
            incr cf_count
            set inst [odb::dbInst_create $cf_block $cf_master $name]
            set group [lrange $loads $i [expr {$i+3}]]
            lassign [[[lindex [lindex $group 0] 1] getInst] getLocation] x y
            $inst setLocation $x $y
            $inst setPlacementStatus PLACED
            set newnet [odb::dbNet_create $cf_block ${name}_net]
            $newnet setSigType CLOCK
            [$inst findITerm A] connect $net
            [$inst findITerm X] connect $newnet
            foreach item $group {
                set term [lindex $item 1]
                $term disconnect
                $term connect $newnet
            }
            incr changed
        }
    }
    puts "CLOCK_FANOUT_REPAIR level=$level inserted=$changed"
    if {$changed == 0} {break}
}

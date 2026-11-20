read_db /work/build/openlane/banked_memory/results/routing/tt_um_vinay_mem_access.odb
set block [ord::get_db_block]
set units [$block getDbUnitsPerMicron]
set ff_count 0
array set areas {}
array set counts {}
foreach inst [$block getInsts] {
 set m [$inst getMaster]
 if {[regexp {__(edf|df|sdf)} [$m getName]]} {incr ff_count}
 set t [$m getType]
 if {![info exists areas($t)]} {set areas($t) 0;set counts($t) 0}
 set areas($t) [expr {$areas($t)+double([$m getWidth])*[$m getHeight]/$units/$units}]
 incr counts($t)
}
foreach t [lsort [array names areas]] {puts "AREA $t $counts($t) $areas($t)"}

puts "ROUTED_FLIP_FLOPS $ff_count"

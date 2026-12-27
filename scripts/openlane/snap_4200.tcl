# Snap all non-filler instances to 4.20 um (4200 DBU) grid aligned with x0 = 151.2 um
# so cell pins at 2.1 + k*4.2 um align directly with metal2 routing tracks.
proc snap_cells_4200 {{pad_dbu 4200}} {
    set block [ord::get_db_block]
    set rows_all [$block getRows]
    set rbb [[lindex $rows_all 0] getBBox]
    set x0 [$rbb xMin]
    set x_max [$rbb xMax]
    set grid 4200

    array unset rows
    foreach inst [$block getInsts] {
        set mname [[$inst getMaster] getName]
        if {[string match "FILLER*" $mname]} { continue }
        set loc [$inst getLocation]
        set y [lindex $loc 1]
        lappend rows($y) $inst
    }

    set snapped 0
    foreach y [lsort -integer [array names rows]] {
        set list_inst $rows($y)
        set pairs {}
        foreach inst $list_inst {
            set loc [$inst getLocation]
            lappend pairs [list [lindex $loc 0] $inst]
        }
        set pairs [lsort -integer -index 0 $pairs]

        set req_pad 0
        set req_nopad 0
        foreach p $pairs {
            set inst [lindex $p 1]
            set w [[$inst getMaster] getWidth]
            set w_grid [expr {(($w + $grid - 1) / $grid) * $grid}]
            incr req_pad [expr {$w_grid + $pad_dbu}]
            incr req_nopad $w_grid
        }
        set avail [expr {$x_max - $x0}]
        set use_pad [expr {$req_pad <= $avail ? $pad_dbu : 0}]

        set cursor $x0
        set placed {}
        foreach p $pairs {
            set orig_x [lindex $p 0]
            set inst [lindex $p 1]
            set w [[$inst getMaster] getWidth]
            set w_grid [expr {(($w + $grid - 1) / $grid) * $grid}]
            set k [expr {round(double($orig_x - $x0) / $grid)}]
            if {$k < 0} { set k 0 }
            set tx [expr {$x0 + int($k) * $grid}]
            if {$tx < $cursor} { set tx $cursor }
            lappend placed [list $inst $tx $w_grid]
            set cursor [expr {$tx + $w_grid + $use_pad}]
        }

        set n [llength $placed]
        set right_limit $x_max
        for {set i [expr {$n - 1}]} {$i >= 0} {incr i -1} {
            set item [lindex $placed $i]
            set inst [lindex $item 0]
            set tx [lindex $item 1]
            set wg [lindex $item 2]
            if {[expr {$tx + $wg}] > $right_limit} {
                set tx [expr {$right_limit - $wg}]
                set rem [expr {($tx - $x0) % $grid}]
                if {$rem != 0} { set tx [expr {$tx - $rem}] }
                lset placed $i [list $inst $tx $wg]
            }
            set right_limit [expr {$tx - $use_pad}]
        }

        foreach item $placed {
            set inst [lindex $item 0]
            set tx [lindex $item 1]
            $inst setLocation $tx $y
            incr snapped
        }
    }
    puts "snap_cells_4200: Snapped $snapped instances to 4.20 um grid (x0=$x0..$x_max)."
}

# Pre-route filler insertion using FILLER1..4 (>=1.0 um) only, so TritonRoute sees
# the full 9.0um VDD/VSS rails across all gaps without 70,000 tiny 0.01um FILLER5s.
proc place_fillers_1um {} {
    set db [ord::get_db]
    set block [ord::get_db_block]
    set rbb [[lindex [$block getRows] 0] getBBox]
    set x0 [$rbb xMin]
    set x_max [$rbb xMax]

    set m1 [$db findMaster "FILLER1"]
    set m2 [$db findMaster "FILLER2"]
    set m3 [$db findMaster "FILLER3"]
    set m4 [$db findMaster "FILLER4"]

    array unset row_insts
    foreach inst [$block getInsts] {
        set loc [$inst getLocation]
        lappend row_insts([lindex $loc 1]) [list [lindex $loc 0] [[$inst getMaster] getWidth]]
    }

    set cnt 0
    foreach row [$block getRows] {
        set bbox [$row getBBox]
        set y [$bbox yMin]
        set orient [$row getOrient]
        set intervals {}
        if {[info exists row_insts($y)]} {
            set intervals [lsort -integer -index 0 $row_insts($y)]
        }
        set cursor $x0
        set gaps {}
        foreach iv $intervals {
            set ix [lindex $iv 0]
            set iw [lindex $iv 1]
            if {$ix > $cursor} {
                lappend gaps [list $cursor $ix]
            }
            if {[expr {$ix + $iw}] > $cursor} {
                set cursor [expr {$ix + $iw}]
            }
        }
        if {$x_max > $cursor} {
            lappend gaps [list $cursor $x_max]
        }

        foreach g $gaps {
            set gx [lindex $g 0]
            set ge [lindex $g 1]
            set rem [expr {$ge - $gx}]
            foreach {master mw} [list $m1 8000 $m2 4000 $m3 2000 $m4 1000] {
                while {$rem >= $mw} {
                    set finst [odb::dbInst_create $block $master "FILLER_PRE_${cnt}"]
                    $finst setOrient $orient
                    $finst setLocation $gx $y
                    $finst setPlacementStatus PLACED
                    incr gx $mw
                    incr rem -$mw
                    incr cnt
                }
            }
        }
    }
    puts "place_fillers_1um: Placed $cnt pre-route FILLER1..4 instances."
}

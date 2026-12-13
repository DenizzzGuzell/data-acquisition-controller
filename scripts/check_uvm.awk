# Optional standalone checker for a single transcript on older hosts.
# Usage: awk -v test=daq_capture_test -f scripts/check_uvm.awk transcript.log
/^[[:space:]]*UVM_ERROR[[:space:]]*:[[:space:]]*[0-9]+[[:space:]]*$/ { errors += $NF; saw_e++ }
/^[[:space:]]*UVM_FATAL[[:space:]]*:[[:space:]]*[0-9]+[[:space:]]*$/ { fatals += $NF; saw_f++ }
/\*E,|\*F,|[Aa]ssertion failed|[Aa]ssertion failure|%Error|DAQ global watchdog/ { failed = 1 }
index($0, "[DAQ_END] " test " completed") { marker++ }
END {
    if (!test || marker != 1 || saw_e != 1 || saw_f != 1 || errors || fatals || failed) {
        print "Check test name, UVM counts, assertion failures and transcript completeness"
        exit 1
    }
    print "Complete UVM transcript with zero errors and fatals"
}

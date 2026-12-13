# Fail closed if a simulator exits successfully after a UVM failure,
# or if the transcript ended before the report server printed its totals.
/^[[:space:]]*UVM_ERROR[[:space:]]*:[[:space:]]*[0-9]+/ { errors = $NF + 0; saw_e = 1 }
/^[[:space:]]*UVM_FATAL[[:space:]]*:[[:space:]]*[0-9]+/ { fatals = $NF + 0; saw_f = 1 }
/\*E,|\*F,|Assertion failed|Assertion failure/ { failed = 1 }
END {
    if (!saw_e || !saw_f || errors || fatals || failed) {
        print "FAIL: check UVM counts, assertion failures and transcript completeness"
        exit 1
    }
    print "PASS: zero UVM errors and fatals"
}

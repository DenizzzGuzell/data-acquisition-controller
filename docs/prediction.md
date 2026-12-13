# Prediction lab

Run `make xrun TEST=daq_prediction_test ARGS=+DAQ_TRACE` and repeat with `TEST=daq_auto_prediction_test`. Both tests use the [same sequence](../tb/sequences/daq_prediction_seq.svh).

| Step | Desired | Mirror | DUT |
| --- | --- | --- | --- |
| Reset | 0x100 | 0x100 | 0x100 |
| MODE.set(2) | 0x104 | 0x100 | 0x100 |
| Frontdoor read | 0x100 | 0x100 | 0x100 |
| Raw write of 0x204, explicit | 0x204 | 0x204 | 0x204 |
| Same raw write, auto | 0x100 | 0x100 | 0x204 |
| Next RAL read, either mode | 0x204 | 0x204 | 0x204 |
| Direct prediction of 0x600 | 0x600 | 0x600 | 0x204 |

A predicted read can overwrite pending desired changes. Save a separate expected value before reading. Comparing returned data only to the newly updated mirror can hide a failing DUT.

## Choose one bus prediction source

Auto prediction uses the result of an access through the RAL map. Explicit prediction uses completed transfers seen by the monitor, including independent raw sequences. Double prediction is particularly risky for toggle fields. Neither mechanism sees an internal hardware change until there is an observation.

The DONE callback sees predicted changes. It cannot establish the clock at which hardware finished. The cycle scoreboard checks IRQ against an independently computed deadline. Volatile fields have explicit `UVM_NO_CHECK` settings for mirror comparisons and dedicated functional checks.

## Three different values on the bus

* With STATUS = 6, write 2 to acknowledge DONE only. The next STATUS read should return 4. Writing back all observed ones would clear both flags.
* With ERR_LOG = 8, a frontdoor read returns 8. The predicted value after the read is zero if no event arrives concurrently.
* On a coincident event the RTL retains the new flag. The bus predictor cannot infer the hidden event. A subsequent read resynchronizes the mirror.

The [backdoor sequence](../tb/sequences/daq_backdoor_seq.svh) demonstrates an HDL peek before and after a destructive frontdoor read. Its temporary gain deposit is restored before further bus activity. A persistent deposit would require a separate reference-model notification. VERSION is a constant with no backdoor path.

See the Accellera implementations of [field prediction](https://github.com/accellera-official/uvm-core/blob/2020.3.1/src/reg/uvm_reg_field.svh) and the [bus predictor](https://github.com/accellera-official/uvm-core/blob/2020.3.1/src/reg/uvm_reg_predictor.svh).

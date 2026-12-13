// The default configuration is identical. Keep the factory test names
// explicit so the regression manifest can be checked without a simulator.
`define DAQ_SCENARIO_TEST(TEST_T, SEQ_T) \
  class TEST_T extends daq_base_test; \
    `uvm_component_utils(TEST_T) \
    function new(string name,uvm_component parent); super.new(name,parent); endfunction \
    virtual function daq_base_seq make_scenario(); \
      SEQ_T scenario = SEQ_T::type_id::create("scenario"); \
      return scenario; \
    endfunction \
  endclass

`DAQ_SCENARIO_TEST(daq_capture_test, daq_capture_seq)
`DAQ_SCENARIO_TEST(daq_exchange_test, daq_exchange_seq)
`DAQ_SCENARIO_TEST(daq_protection_test, daq_protection_seq)
`DAQ_SCENARIO_TEST(daq_rollover_test, daq_rollover_seq)
`DAQ_SCENARIO_TEST(daq_timing_test, daq_timing_seq)
`DAQ_SCENARIO_TEST(daq_live_reset_test, daq_live_reset_seq)
`DAQ_SCENARIO_TEST(daq_stream_stress_test, daq_stream_stress_seq)
`DAQ_SCENARIO_TEST(daq_service_test, daq_service_seq)
`DAQ_SCENARIO_TEST(daq_counter_boundary_test, daq_counter_boundary_seq)
`undef DAQ_SCENARIO_TEST

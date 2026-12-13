// Observe the prediction without modifying its inout result.
class daq_done_callback extends uvm_reg_cbs;
  `uvm_object_utils(daq_done_callback)
  int unsigned changes;
  function new(string name="daq_done_callback"); super.new(name); endfunction
  virtual function void post_predict(input uvm_reg_field fld,
      input uvm_reg_data_t previous, inout uvm_reg_data_t value,
      input uvm_predict_e kind,
`ifdef DAQ_UVM12
      input uvm_path_e path,
`else
      input uvm_door_e path,
`endif
      input uvm_reg_map map);
    if (value != previous) begin
      changes++;
      `uvm_info("DONE",$sformatf("%s %0h -> %0h (%s)",
                fld.get_full_name(),previous,value,kind.name()),UVM_MEDIUM)
    end
  endfunction
endclass

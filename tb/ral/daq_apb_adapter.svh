class daq_apb_adapter extends uvm_reg_adapter;
  `uvm_object_utils(daq_apb_adapter)
  function new(string name="daq_apb_adapter");
    super.new(name);
    supports_byte_enable = 0;
    provides_responses = 0; // driver returns data in the same request
  endfunction
  virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    apb_item tr = apb_item::type_id::create("reg_access");
    tr.addr = rw.addr[31:0];
    tr.write = (rw.kind == UVM_WRITE);
    tr.wdata = tr.write ? rw.data[31:0] : '0;
    return tr;
  endfunction
  virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    apb_item tr;
    if (!$cast(tr,bus_item)) `uvm_fatal("ADAPTER","Expected apb_item")
    rw.kind = tr.write ? UVM_WRITE : UVM_READ;
    rw.addr = tr.addr;
    rw.data = tr.write ? tr.wdata : tr.rdata;
    rw.n_bits = 32;
    rw.byte_en = '1;
    if (tr.slverr !== 1'b0) rw.status = UVM_NOT_OK;
    else if (!tr.write && $isunknown(tr.rdata)) rw.status = UVM_HAS_X;
    else rw.status = UVM_IS_OK;
  endfunction
endclass

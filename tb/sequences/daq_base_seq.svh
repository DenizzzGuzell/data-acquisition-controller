// Raw APB transactions bypass RAL access checks. Use them for illegal
// addresses, write protection, or traffic from a second software client.
class apb_access_seq extends uvm_sequence #(apb_item);
  `uvm_object_utils(apb_access_seq)
  bit wr, expect_error;
  bit [31:0] address, payload;
  logic [31:0] response_data;
  function new(string name="apb_access_seq"); super.new(name); endfunction
  task body();
    apb_item tr = apb_item::type_id::create("tr");
    start_item(tr);
    tr.addr = address;
    tr.write = wr;
    tr.wdata = payload;
    finish_item(tr);
    response_data = tr.rdata;
    if (tr.slverr !== expect_error) `uvm_error("RESPONSE",tr.convert2string())
  endtask
endclass

class daq_base_seq extends uvm_sequence #(uvm_sequence_item);
  `uvm_object_utils(daq_base_seq)
  `uvm_declare_p_sequencer(daq_virtual_sequencer)
  daq_reg_block ral;
  daq_config cfg;
  apb_sequencer bus;
  virtual apb_if vif;
  function new(string name="daq_base_seq"); super.new(name); endfunction
  virtual task pre_start();
    super.pre_start();
    if (p_sequencer == null) `uvm_fatal("SEQ","Start on env.vsqr")
    ral = p_sequencer.ral;
    bus = p_sequencer.bus;
    cfg = p_sequencer.cfg;
    vif = cfg.bus.vif;
    if (bus == null) `uvm_fatal("PASSIVE","Stimulus requires an active agent")
  endtask
  function void require_ok(uvm_status_e st, string context_name);
    if (st != UVM_IS_OK)
      `uvm_fatal("RAL",$sformatf("%s returned %s",context_name,st.name()))
  endfunction
  function void check_data(string label,uvm_reg_data_t got,uvm_reg_data_t wanted);
    if (got !== wanted)
      `uvm_error("VALUE",$sformatf("%s got=%h expected=%h",label,got,wanted))
  endfunction
  task wr(uvm_reg rg,uvm_reg_data_t data);
    uvm_status_e st;
    // The physical sequencer comes from the map. The parent comes from
    // this running sequence, including any ancestor that holds a lock.
    rg.write(st,data,UVM_FRONTDOOR,ral.apb_map,this);
    require_ok(st,rg.get_name());
  endtask
  task rd(uvm_reg rg,output uvm_reg_data_t data);
    uvm_status_e st;
    rg.read(st,data,UVM_FRONTDOOR,ral.apb_map,this);
    require_ok(st,rg.get_name());
  endtask
  task expect_reg(uvm_reg rg,uvm_reg_data_t wanted);
    uvm_reg_data_t data;
    rd(rg,data);
    check_data(rg.get_name(),data,wanted);
  endtask
  task flush_reg(uvm_reg rg);
    uvm_status_e st;
    if (rg.needs_update()) begin
      rg.update(st,UVM_FRONTDOOR,ral.apb_map,this);
      require_ok(st,rg.get_name());
    end
  endtask
  task raw(bit wr_en, bit [31:0] off, bit [31:0] data, bit error_expected=0);
    apb_access_seq s = apb_access_seq::type_id::create("raw");
    s.address = DAQ_BASE + off;
    s.wr = wr_en;
    s.payload = data;
    s.expect_error = error_expected;
    s.start(bus,this);
  endtask
  task wait_done();
    uvm_reg_data_t data;
    repeat (cfg.poll_limit) begin
      rd(ral.status_reg,data);
      if (data[1] && !data[0]) return;
    end
    `uvm_fatal("POLL","No completion before polling limit")
  endtask
endclass

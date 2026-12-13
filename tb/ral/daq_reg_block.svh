class daq_reg_block extends uvm_reg_block;
  `uvm_object_utils(daq_reg_block)
  rand daq_ctrl_reg ctrl;
  daq_status_reg status_reg;
  rand daq_irq_en_reg irq_en;
  daq_err_log_reg err_log;
  daq_version_reg version_reg;
  rand daq_gain_reg gain[4];
  daq_result_reg result_reg[4];
  rand daq_cap_cfg_reg cap_cfg;
  daq_cap_status_reg cap_status;
  daq_record_reg pop_data;
  daq_record_reg head_data;
  daq_counter_reg scan_count;
  daq_command_reg command;
  daq_counter_reg drop_count;
  uvm_mem scratch_mem;
  uvm_reg_map apb_map;

  function new(string name="daq_reg_block");
    super.new(name,UVM_NO_COVERAGE);
  endfunction

  virtual function void build();
    apb_map = create_map("apb_map",DAQ_BASE,4,UVM_LITTLE_ENDIAN,1);
    default_map = apb_map;
    add_hdl_path("tb_top.dut");

    ctrl = daq_ctrl_reg::type_id::create("ctrl");
    ctrl.configure(this,null,"ctrl_q");
    ctrl.build();
    apb_map.add_reg(ctrl,'h00,"RW");

    status_reg = daq_status_reg::type_id::create("status_reg");
    status_reg.configure(this);
    status_reg.build();
    // Three distinct HDL objects form a single logical register.
    status_reg.add_hdl_path_slice("busy",0,1,1);
    status_reg.add_hdl_path_slice("done",1,1);
    status_reg.add_hdl_path_slice("overflow",2,1);
    apb_map.add_reg(status_reg,'h04,"RW");

    irq_en = daq_irq_en_reg::type_id::create("irq_en");
    irq_en.configure(this,null,"irq_en_q");
    irq_en.build();
    apb_map.add_reg(irq_en,'h08,"RW");

    err_log = daq_err_log_reg::type_id::create("err_log");
    err_log.configure(this,null,"err_log_q");
    err_log.build();
    apb_map.add_reg(err_log,'h0c,"RO");

    version_reg = daq_version_reg::type_id::create("version_reg");
    version_reg.configure(this); // constant, frontdoor only
    version_reg.build();
    apb_map.add_reg(version_reg,'h10,"RO");

    foreach (gain[i]) begin
      gain[i] = daq_gain_reg::type_id::create($sformatf("gain_%0d",i));
      gain[i].configure(this,null,$sformatf("gain_q[%0d]",i));
      gain[i].build();
      apb_map.add_reg(gain[i],'h20+4*i,"RW");
      result_reg[i] = daq_result_reg::type_id::create($sformatf("result_%0d",i));
      result_reg[i].configure(this);
      result_reg[i].build();
      result_reg[i].add_hdl_path_slice($sformatf("result_q[%0d]",i),0,16,1);
      apb_map.add_reg(result_reg[i],'h40+4*i,"RO");
    end
    cap_cfg = daq_cap_cfg_reg::type_id::create("cap_cfg");
    cap_cfg.configure(this);
    cap_cfg.build();
    apb_map.add_reg(cap_cfg,'h50,"RW");
    cap_status = daq_cap_status_reg::type_id::create("cap_status");
    cap_status.configure(this);
    cap_status.build();
    apb_map.add_reg(cap_status,'h54,"RW");
    pop_data = daq_record_reg::type_id::create("pop_data");
    pop_data.configure(this);
    pop_data.build();
    apb_map.add_reg(pop_data,'h58,"RO");
    head_data = daq_record_reg::type_id::create("head_data");
    head_data.configure(this);
    head_data.build();
    apb_map.add_reg(head_data,'h5c,"RO");
    scan_count = daq_counter_reg::type_id::create("scan_count");
    scan_count.configure(this,null,"scan_count");
    scan_count.build();
    apb_map.add_reg(scan_count,'h60,"RO");
    command = daq_command_reg::type_id::create("command");
    command.configure(this);
    command.build();
    apb_map.add_reg(command,'h64,"WO");
    drop_count = daq_counter_reg::type_id::create("drop_count");
    drop_count.configure(this,null,"drop_count");
    drop_count.build();
    apb_map.add_reg(drop_count,'h68,"RO");

    scratch_mem = new("scratch_mem",64,32,"RW",UVM_NO_COVERAGE);
    scratch_mem.configure(this,"scratch_mem_q");
    apb_map.add_mem(scratch_mem,'h100,"RW");
    lock_model();
  endfunction
endclass

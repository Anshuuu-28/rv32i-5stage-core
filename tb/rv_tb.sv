`timescale 1ns/1ps

module rv_tb;
  parameter bit BP_EN = 1;
  localparam int BAUD   = 115_200;
  localparam int CLK_HZ = BAUD * 16 * 2;

  logic clk = 0, rst = 1;
  always #5 clk = ~clk;

  logic        uart_tx, halt;
  logic        rx_line = 1'b1;
  logic [7:0]  gpio_out;
  logic [31:0] exit_code;
  logic        r_valid, r_st;
  logic [31:0] r_pc, r_instr, r_rd_data, r_st_addr, r_st_data;
  logic [4:0]  r_rd;
  logic [3:0]  r_st_strb;

  soc #(.CLK_HZ(CLK_HZ), .BAUD(BAUD), .BP_EN(BP_EN)) dut (
    .clk, .rst, .uart_rx_pin(rx_line), .uart_tx_pin(uart_tx), .gpio_in(8'hA5), .gpio_out, .halt, .exit_code,
    .retire_valid(r_valid), .retire_pc(r_pc), .retire_instr(r_instr), .retire_rd(r_rd),
    .retire_rd_data(r_rd_data), .retire_st(r_st), .retire_st_addr(r_st_addr),
    .retire_st_data(r_st_data), .retire_st_strb(r_st_strb)
  );

  // UART monitor
  logic       mon_tick, mon_valid, mon_ferr;
  logic [7:0] mon_data;
  string      uart_log = "";
  baud_gen #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) u_mon_baud (.clk, .rst, .tick16(mon_tick));
  uart_rx u_mon_rx (.clk, .rst, .tick16(mon_tick), .rx(uart_tx), .valid(mon_valid), .data(mon_data), .frame_err(mon_ferr));
  always @(posedge clk) if (mon_valid) begin
    if (mon_data == 8'h0A)      uart_log = {uart_log, "\\n"};
    else if (mon_data == 8'h0D) uart_log = {uart_log, "\\r"};
    else                        uart_log = {uart_log, string'(mon_data)};
  end

  // retire trace
  integer trace_fd = 0;
  string  trace_path;
  longint retired = 0, cycles = 0, exit_cycles = 0, exit_retired = 0;

  function automatic logic [31:0] expand(input logic [3:0] s);
    return {{8{s[3]}}, {8{s[2]}}, {8{s[1]}}, {8{s[0]}}};
  endfunction

  always @(posedge clk) if (!rst) begin
    cycles++;
    if (r_valid) begin
      retired++;
      if (r_st && r_st_addr == 32'h2000_001C && exit_cycles == 0) begin exit_cycles = cycles; exit_retired = retired; end
      if (trace_fd != 0) begin
        $fwrite(trace_fd, "%08x %08x %02d %08x", r_pc, r_instr, r_rd, r_rd_data);
        if (r_st) $fwrite(trace_fd, " ST %08x %08x %x", r_st_addr, r_st_data & expand(r_st_strb), r_st_strb);
        $fwrite(trace_fd, "\n");
      end
    end
  end

  // functional coverage counters
  longint c_fwd_mem_a, c_fwd_mem_b, c_fwd_wb_a, c_fwd_wb_b, c_stall, c_branch, c_taken, c_mispred;
  longint c_jal, c_jalr, c_load, c_store, c_id_redirect, c_ex_redirect, c_pred_taken;
  initial begin
    c_fwd_mem_a = 0; c_fwd_mem_b = 0; c_fwd_wb_a = 0; c_fwd_wb_b = 0; c_stall = 0; c_branch = 0;
    c_taken = 0; c_mispred = 0; c_jal = 0; c_jalr = 0; c_load = 0; c_store = 0;
    c_id_redirect = 0; c_ex_redirect = 0; c_pred_taken = 0;
  end

  always @(posedge clk) if (!rst) begin
    if (dut.u_core.fwd_a_sel == 2'd1) c_fwd_mem_a++;
    if (dut.u_core.fwd_b_sel == 2'd1) c_fwd_mem_b++;
    if (dut.u_core.fwd_a_sel == 2'd2) c_fwd_wb_a++;
    if (dut.u_core.fwd_b_sel == 2'd2) c_fwd_wb_b++;
    if (dut.u_core.stall) c_stall++;
    if (dut.u_core.branch_ex) begin
      c_branch++;
      if (dut.u_core.cmp) c_taken++;
      if (dut.u_core.pred_ex) c_pred_taken++;
    end
    if (dut.u_core.mispredict) c_mispred++;
    if (dut.u_core.jal_ex) c_jal++;
    if (dut.u_core.jalr_ex) c_jalr++;
    if (dut.u_core.load_ex) c_load++;
    if (dut.u_core.store_ex) c_store++;
    if (dut.u_core.id_redirect) c_id_redirect++;
    if (dut.u_core.ex_redirect) c_ex_redirect++;
  end

  string  rxhex;
  initial begin
    if ($value$plusargs("rx=%s", rxhex)) begin
      wait (!rst);
      repeat (300) @(posedge clk);
      for (int i = 0; i + 1 < rxhex.len(); i += 2) begin
        logic [7:0] b;
        void'($sscanf(rxhex.substr(i, i + 1), "%h", b));
        rx_line = 1'b0; repeat (2 * 16) @(posedge clk);
        for (int k = 0; k < 8; k++) begin rx_line = b[k]; repeat (2 * 16) @(posedge clk); end
        rx_line = 1'b1; repeat (2 * 16 * 2) @(posedge clk);
      end
    end
  end

  longint maxcycles;
  int drain = 0;
  bit done = 0;

  always @(posedge clk) if (!rst) begin
    if (halt) drain <= drain + 1;
    if (drain == 400) done = 1;
    if (cycles >= maxcycles && !done) begin
      if ($test$plusargs("timeout_ok")) done = 1;
      else begin
        $display("TIMEOUT after %0d cycles", maxcycles);
        $fatal(1, "timeout");
      end
    end
  end

  string  hexf;

  initial begin
    if (!$value$plusargs("hex=%s", hexf)) $fatal(1, "missing +hex=");
    if (!$value$plusargs("maxcycles=%d", maxcycles)) maxcycles = 2_000_000;
    if ($value$plusargs("trace=%s", trace_path)) trace_fd = $fopen(trace_path, "w");
    repeat (4) @(posedge clk);
    rst = 0;
    wait (done);
    if (trace_fd != 0) $fclose(trace_fd);
    $display("EXIT code=%0d cycles=%0d retired=%0d", exit_code, exit_cycles, exit_retired);
    $display("UART: %s", uart_log);
    $display("GPIO: %0d", gpio_out);
    $display("COV fwd_mem_a=%0d fwd_mem_b=%0d fwd_wb_a=%0d fwd_wb_b=%0d stall=%0d branch=%0d taken=%0d pred_taken=%0d mispredict=%0d jal=%0d jalr=%0d load=%0d store=%0d id_redirect=%0d ex_redirect=%0d",
             c_fwd_mem_a, c_fwd_mem_b, c_fwd_wb_a, c_fwd_wb_b, c_stall, c_branch, c_taken, c_pred_taken,
             c_mispred, c_jal, c_jalr, c_load, c_store, c_id_redirect, c_ex_redirect);
    $finish;
  end
endmodule

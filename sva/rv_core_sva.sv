module rv_core_sva (
  input logic        clk, rst,
  input logic        stall, ex_redirect, id_redirect,
  input logic        valid_id, valid_ex, valid_wb, load_mem, regw_wb,
  input logic [1:0]  fwd_a_sel, fwd_b_sel,
  input logic [31:0] pc_f, retire_pc,
  input logic [4:0]  rd_wb,
  input logic        retire_valid, retire_st
);
  default clocking cb @(posedge clk); endclocking

  p_no_stall_with_redirect: assert property (disable iff (rst) !(stall && ex_redirect));
  p_stall_inserts_bubble:   assert property (disable iff (rst) stall |=> !valid_ex);
  p_stall_holds_pc:         assert property (disable iff (rst) (stall && !ex_redirect) |=> $stable(pc_f));
  p_ex_redirect_flushes:    assert property (disable iff (rst) ex_redirect |=> (!valid_id && !valid_ex));
  p_id_redirect_flushes_if: assert property (disable iff (rst) (id_redirect && !ex_redirect) |=> !valid_id);
  p_no_forward_from_load_a: assert property (disable iff (rst) (fwd_a_sel == 2'd1) |-> !load_mem);
  p_no_forward_from_load_b: assert property (disable iff (rst) (fwd_b_sel == 2'd1) |-> !load_mem);
  p_no_x0_writeback:        assert property (disable iff (rst) regw_wb |-> (rd_wb != 5'd0));
  p_retire_pc_aligned:      assert property (disable iff (rst) retire_valid |-> (retire_pc[1:0] == 2'b00));
  p_bubble_no_store:        assert property (disable iff (rst) !valid_wb |-> !retire_st);

  c_stall:       cover property (stall);
  c_ex_redirect: cover property (ex_redirect);
  c_id_redirect: cover property (id_redirect);
endmodule
bind rv_core rv_core_sva u_sva (.clk, .rst, .stall, .ex_redirect, .id_redirect, .valid_id, .valid_ex,
  .valid_wb, .load_mem, .regw_wb, .fwd_a_sel, .fwd_b_sel, .pc_f, .retire_pc, .rd_wb, .retire_valid, .retire_st);

module regfile_sva (
  input logic        clk,
  input logic [4:0]  ra1, ra2,
  input logic [31:0] rd1, rd2
);
  p_x0_reads_zero_1: assert property (@(posedge clk) (ra1 == 5'd0) |-> (rd1 == 32'd0));
  p_x0_reads_zero_2: assert property (@(posedge clk) (ra2 == 5'd0) |-> (rd2 == 32'd0));
endmodule
bind regfile regfile_sva u_sva (.clk, .ra1, .ra2, .rd1, .rd2);

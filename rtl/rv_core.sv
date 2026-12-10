module rv_core #(
  parameter bit BP_EN  = 1,
  parameter int BHT_AW = 6
) (
  input  logic        clk,
  input  logic        rst,

  output logic [31:0] imem_addr,
  input  logic [31:0] imem_rdata,

  output logic [31:0] d_addr,
  output logic [31:0] d_wdata,
  output logic [3:0]  d_wstrb,
  output logic        d_re,
  input  logic [31:0] d_rdata,

  output logic        retire_valid,
  output logic [31:0] retire_pc,
  output logic [31:0] retire_instr,
  output logic [4:0]  retire_rd,
  output logic [31:0] retire_rd_data,
  output logic        retire_st,
  output logic [31:0] retire_st_addr,
  output logic [31:0] retire_st_data,
  output logic [3:0]  retire_st_strb
);
  localparam logic [31:0] NOP = 32'h0000_0013;

  // ---------------------------------------------------------------- IF
  logic [31:0] pc_f;
  logic        stall, ex_redirect, id_redirect;
  logic [31:0] ex_target, id_target;

  assign imem_addr = pc_f;

  always_ff @(posedge clk) begin
    if (rst)               pc_f <= 32'h0;
    else if (ex_redirect)  pc_f <= ex_target;
    else if (stall)        pc_f <= pc_f;
    else if (id_redirect)  pc_f <= id_target;
    else                   pc_f <= pc_f + 32'd4;
  end

  logic        valid_id;
  logic [31:0] pc_id, instr_id;

  always_ff @(posedge clk) begin
    if (rst || ex_redirect || (!stall && id_redirect)) begin
      valid_id <= 1'b0;
      instr_id <= NOP;
      pc_id    <= 32'h0;
    end else if (!stall) begin
      valid_id <= 1'b1;
      instr_id <= imem_rdata;
      pc_id    <= pc_f;
    end
  end

  // ---------------------------------------------------------------- ID
  logic        id_lui, id_auipc, id_jal, id_jalr, id_branch, id_load, id_store;
  logic        id_alu_src_imm, id_reg_write, id_uses_rs1, id_uses_rs2;
  logic [3:0]  id_alu_op;
  logic [31:0] id_imm, id_rv1, id_rv2;
  logic        bht_pred, pred_id;

  wire [4:0] id_rs1 = instr_id[19:15];
  wire [4:0] id_rs2 = instr_id[24:20];
  wire [4:0] id_rd  = instr_id[11:7];

  rv_decode u_dec (
    .instr(instr_id), .is_lui(id_lui), .is_auipc(id_auipc), .is_jal(id_jal), .is_jalr(id_jalr),
    .is_branch(id_branch), .is_load(id_load), .is_store(id_store), .alu_src_imm(id_alu_src_imm),
    .reg_write(id_reg_write), .uses_rs1(id_uses_rs1), .uses_rs2(id_uses_rs2), .alu_op(id_alu_op)
  );

  rv_imm u_imm (.instr(instr_id), .imm(id_imm));

  logic        wb_we;
  logic [4:0]  wb_rd_idx;
  logic [31:0] wb_data;

  regfile u_rf (
    .clk, .we(wb_we), .ra1(id_rs1), .ra2(id_rs2), .wa(wb_rd_idx), .wd(wb_data),
    .rd1(id_rv1), .rd2(id_rv2)
  );

  logic        branch_ex, load_ex;
  logic [4:0]  rd_ex;
  logic        ex_taken;

  bht #(.AW(BHT_AW)) u_bht (
    .clk, .rd_pc(pc_id), .pred_taken(bht_pred),
    .upd_en(branch_ex), .upd_pc(pc_ex), .upd_taken(ex_taken)
  );

  assign pred_id = BP_EN && id_branch && bht_pred;

  assign stall = valid_id && load_ex && (rd_ex != 5'd0) &&
                 ((id_uses_rs1 && id_rs1 == rd_ex) || (id_uses_rs2 && id_rs2 == rd_ex));

  assign id_redirect = valid_id && !stall && (id_jal || pred_id);
  assign id_target   = pc_id + id_imm;

  logic        valid_ex;
  logic [31:0] pc_ex, instr_ex, rv1_ex, rv2_ex, imm_ex;
  logic [4:0]  rs1_ex, rs2_ex;
  logic        lui_ex, auipc_ex, jal_ex, jalr_ex, store_ex, alusrc_ex, regw_ex, pred_ex;
  logic [3:0]  aluop_ex;
  logic [2:0]  f3_ex;

  wire id_bubble = rst || ex_redirect || stall || !valid_id;

  always_ff @(posedge clk) begin
    valid_ex  <= !id_bubble;
    pc_ex     <= pc_id;
    instr_ex  <= instr_id;
    rs1_ex    <= (id_uses_rs1 && !id_bubble) ? id_rs1 : 5'd0;
    rs2_ex    <= (id_uses_rs2 && !id_bubble) ? id_rs2 : 5'd0;
    rd_ex     <= id_rd;
    rv1_ex    <= id_rv1;
    rv2_ex    <= id_rv2;
    imm_ex    <= id_imm;
    f3_ex     <= instr_id[14:12];
    aluop_ex  <= id_alu_op;
    alusrc_ex <= id_alu_src_imm;
    pred_ex   <= pred_id;
    lui_ex    <= !id_bubble && id_lui;
    auipc_ex  <= !id_bubble && id_auipc;
    jal_ex    <= !id_bubble && id_jal;
    jalr_ex   <= !id_bubble && id_jalr;
    branch_ex <= !id_bubble && id_branch;
    load_ex   <= !id_bubble && id_load;
    store_ex  <= !id_bubble && id_store;
    regw_ex   <= !id_bubble && id_reg_write && (id_rd != 5'd0);
  end

  // ---------------------------------------------------------------- EX
  logic        regw_mem, load_mem;
  logic [4:0]  rd_mem;
  logic [31:0] result_mem;
  logic        regw_wb;
  logic [4:0]  rd_wb;

  logic [1:0]  fwd_a_sel, fwd_b_sel;
  logic [31:0] fa, fb;

  always_comb begin
    fwd_a_sel = 2'd0;
    fwd_b_sel = 2'd0;
    if (rs1_ex != 5'd0) begin
      if (regw_mem && rd_mem == rs1_ex)     fwd_a_sel = 2'd1;
      else if (regw_wb && rd_wb == rs1_ex)  fwd_a_sel = 2'd2;
    end
    if (rs2_ex != 5'd0) begin
      if (regw_mem && rd_mem == rs2_ex)     fwd_b_sel = 2'd1;
      else if (regw_wb && rd_wb == rs2_ex)  fwd_b_sel = 2'd2;
    end
    fa = (fwd_a_sel == 2'd1) ? result_mem : (fwd_a_sel == 2'd2) ? wb_data : rv1_ex;
    fb = (fwd_b_sel == 2'd1) ? result_mem : (fwd_b_sel == 2'd2) ? wb_data : rv2_ex;
  end

  wire [31:0] alu_a = auipc_ex ? pc_ex : lui_ex ? 32'b0 : fa;
  wire [31:0] alu_b = alusrc_ex ? imm_ex : fb;
  logic [31:0] alu_y;

  rv_alu u_alu (.a(alu_a), .b(alu_b), .op(aluop_ex), .y(alu_y));

  logic cmp;
  always_comb begin
    case (f3_ex)
      3'b000:  cmp = (fa == fb);
      3'b001:  cmp = (fa != fb);
      3'b100:  cmp = ($signed(fa) <  $signed(fb));
      3'b101:  cmp = ($signed(fa) >= $signed(fb));
      3'b110:  cmp = (fa <  fb);
      3'b111:  cmp = (fa >= fb);
      default: cmp = 1'b0;
    endcase
  end

  wire mispredict = branch_ex && (cmp != pred_ex);
  assign ex_taken    = cmp;
  assign ex_redirect = jalr_ex || mispredict;
  assign ex_target   = jalr_ex ? ((fa + imm_ex) & 32'hFFFF_FFFE)
                     : cmp     ? (pc_ex + imm_ex)
                     :           (pc_ex + 32'd4);

  wire [31:0] ex_result = (jal_ex || jalr_ex) ? (pc_ex + 32'd4) : alu_y;

  logic        valid_mem, store_mem;
  logic [31:0] pc_mem, instr_mem, sdata_mem;
  logic [2:0]  f3_mem;

  always_ff @(posedge clk) begin
    valid_mem  <= valid_ex && !rst;
    pc_mem     <= pc_ex;
    instr_mem  <= instr_ex;
    rd_mem     <= rd_ex;
    f3_mem     <= f3_ex;
    result_mem <= ex_result;
    sdata_mem  <= fb;
    regw_mem   <= regw_ex && !rst;
    load_mem   <= load_ex && !rst;
    store_mem  <= store_ex && !rst;
  end


  // ---------------------------------------------------------------- MEM
  logic [3:0] strb;

  always_comb begin
    case (f3_mem[1:0])
      2'b00:   begin d_wdata = {4{sdata_mem[7:0]}};  strb = 4'b0001 << result_mem[1:0]; end
      2'b01:   begin d_wdata = {2{sdata_mem[15:0]}}; strb = 4'b0011 << {result_mem[1], 1'b0}; end
      default: begin d_wdata = sdata_mem;            strb = 4'b1111; end
    endcase
  end

  assign d_addr  = result_mem;
  assign d_re    = load_mem;
  assign d_wstrb = store_mem ? strb : 4'b0000;

  logic [31:0] shifted, load_data;
  always_comb begin
    shifted = d_rdata >> {result_mem[1:0], 3'b000};
    case (f3_mem)
      3'b000:  load_data = {{24{shifted[7]}},  shifted[7:0]};
      3'b001:  load_data = {{16{shifted[15]}}, shifted[15:0]};
      3'b100:  load_data = {24'b0, shifted[7:0]};
      3'b101:  load_data = {16'b0, shifted[15:0]};
      default: load_data = shifted;
    endcase
  end

  logic        valid_wb, store_wb;
  logic [31:0] pc_wb, instr_wb, st_addr_wb, st_data_wb;
  logic [3:0]  st_strb_wb;

  always_ff @(posedge clk) begin
    valid_wb   <= valid_mem && !rst;
    pc_wb      <= pc_mem;
    instr_wb   <= instr_mem;
    rd_wb      <= rd_mem;
    regw_wb    <= regw_mem && !rst;
    wb_data    <= load_mem ? load_data : result_mem;
    store_wb   <= store_mem && !rst;
    st_addr_wb <= result_mem;
    st_data_wb <= d_wdata;
    st_strb_wb <= d_wstrb;
  end

  // ---------------------------------------------------------------- WB
  assign wb_we     = regw_wb;
  assign wb_rd_idx = rd_wb;

  assign retire_valid   = valid_wb;
  assign retire_pc      = pc_wb;
  assign retire_instr   = instr_wb;
  assign retire_rd      = regw_wb ? rd_wb : 5'd0;
  assign retire_rd_data = regw_wb ? wb_data : 32'd0;
  assign retire_st      = valid_wb && store_wb;
  assign retire_st_addr = st_addr_wb;
  assign retire_st_data = st_data_wb;
  assign retire_st_strb = st_strb_wb;
endmodule

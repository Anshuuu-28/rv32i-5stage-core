// verilator lint_off UNUSEDSIGNAL
module soc_top #(
  parameter int CLK_HZ = 100_000_000,
  parameter int BAUD   = 115_200
) (
  input  logic       clk,
  input  logic       btn_rst,
  input  logic       uart_rx_pin,
  output logic       uart_tx_pin,
  input  logic [7:0] sw,
  output logic [7:0] led
);
  logic rst_s1, rst;
  always_ff @(posedge clk) {rst, rst_s1} <= {rst_s1, btn_rst};

  logic        halt;
  logic [31:0] exit_code;
  logic        r_valid, r_st;
  logic [31:0] r_pc, r_instr, r_rd_data, r_st_addr, r_st_data;
  logic [4:0]  r_rd;
  logic [3:0]  r_st_strb;

  soc #(.CLK_HZ(CLK_HZ), .BAUD(BAUD), .IMEM_AW(10), .DMEM_AW(10),
       .INIT_FILE("sw/hello.hex"), .DATA_FILE("sw/hello.data.hex")) u_soc (
    .clk, .rst, .uart_rx_pin, .uart_tx_pin, .gpio_in(sw), .gpio_out(led), .halt, .exit_code,
    .retire_valid(r_valid), .retire_pc(r_pc), .retire_instr(r_instr), .retire_rd(r_rd),
    .retire_rd_data(r_rd_data), .retire_st(r_st), .retire_st_addr(r_st_addr),
    .retire_st_data(r_st_data), .retire_st_strb(r_st_strb)
  );
endmodule

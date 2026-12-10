// verilator lint_off UNUSEDSIGNAL
module soc #(
  parameter int CLK_HZ  = 100_000_000,
  parameter int BAUD    = 115_200,
  parameter int IMEM_AW = 12,
  parameter int DMEM_AW = 12,
  parameter bit BP_EN   = 1,
  parameter     INIT_FILE = "",
  parameter     DATA_FILE = ""
) (
  input  logic        clk,
  input  logic        rst,
  input  logic        uart_rx_pin,
  output logic        uart_tx_pin,
  input  logic [7:0]  gpio_in,
  output logic [7:0]  gpio_out,
  output logic        halt,
  output logic [31:0] exit_code,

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
  // memory map: IMEM 0x0000_0000, DMEM 0x1000_0000, MMIO 0x2000_0000
  // MMIO: 00 UART_TX  04 UART_STATUS{rx_full,tx_ready}  08 UART_RX  0C GPIO_OUT
  //       10 GPIO_IN  14 CYCLES  1C EXIT

  logic [31:0] imem_addr, imem_rdata;
  logic [31:0] d_addr, d_wdata, d_rdata;
  logic [3:0]  d_wstrb;
  logic        d_re;

  rv_core #(.BP_EN(BP_EN)) u_core (
    .clk, .rst, .imem_addr, .imem_rdata,
    .d_addr, .d_wdata, .d_wstrb, .d_re, .d_rdata,
    .retire_valid, .retire_pc, .retire_instr, .retire_rd, .retire_rd_data,
    .retire_st, .retire_st_addr, .retire_st_data, .retire_st_strb
  );

  // ------------------------------------------------------------ memories
  logic [31:0] imem [2**IMEM_AW];
  logic [31:0] dmem [2**DMEM_AW];

`ifndef SYNTHESIS
  string hexfile, datafile;
  initial begin
    if ($value$plusargs("hex=%s", hexfile))   $readmemh(hexfile, imem);
    if ($value$plusargs("data=%s", datafile)) $readmemh(datafile, dmem);
  end
`endif
  initial begin
    if (INIT_FILE != "") $readmemh(INIT_FILE, imem);
    if (DATA_FILE != "") $readmemh(DATA_FILE, dmem);
  end

  assign imem_rdata = imem[imem_addr[IMEM_AW+1:2]];

  wire ram_sel  = (d_addr[31:28] == 4'h1);
  wire mmio_sel = (d_addr[31:28] == 4'h2);
  wire [DMEM_AW-1:0] dw = d_addr[DMEM_AW+1:2];
  wire [5:0] moff = d_addr[7:2];

  always_ff @(posedge clk)
    if (ram_sel) begin
      if (d_wstrb[0]) dmem[dw][7:0]   <= d_wdata[7:0];
      if (d_wstrb[1]) dmem[dw][15:8]  <= d_wdata[15:8];
      if (d_wstrb[2]) dmem[dw][23:16] <= d_wdata[23:16];
      if (d_wstrb[3]) dmem[dw][31:24] <= d_wdata[31:24];
    end

  // ------------------------------------------------------------ peripherals
  wire mmio_wr = mmio_sel && (d_wstrb != 4'b0);
  wire mmio_rd = mmio_sel && d_re;

  logic        tick16, tx_ready, rx_valid, rx_ferr, rx_full;
  logic [7:0]  rx_data, rx_hold;
  logic [31:0] cycles;

  baud_gen #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) u_baud (.clk, .rst, .tick16);
  uart_tx u_utx (.clk, .rst, .tick16, .valid(mmio_wr && moff == 6'd0), .data(d_wdata[7:0]),
                 .ready(tx_ready), .tx(uart_tx_pin));
  uart_rx u_urx (.clk, .rst, .tick16, .rx(uart_rx_pin), .valid(rx_valid), .data(rx_data),
                 .frame_err(rx_ferr));

  always_ff @(posedge clk) begin
    if (rst) begin
      rx_full <= 1'b0; rx_hold <= 8'b0; gpio_out <= 8'b0; halt <= 1'b0; exit_code <= 32'b0; cycles <= 32'b0;
    end else begin
      cycles <= cycles + 32'd1;
      if (mmio_rd && moff == 6'd2) rx_full <= 1'b0;
      if (rx_valid) begin rx_hold <= rx_data; rx_full <= 1'b1; end
      if (mmio_wr && moff == 6'd3) gpio_out <= d_wdata[7:0];
      if (mmio_wr && moff == 6'd7) begin halt <= 1'b1; exit_code <= d_wdata; end
    end
  end

  always_comb begin
    d_rdata = 32'b0;
    if (ram_sel) d_rdata = dmem[dw];
    else if (mmio_sel) begin
      case (moff)
        6'd1:    d_rdata = {30'b0, rx_full, tx_ready};
        6'd2:    d_rdata = {24'b0, rx_hold};
        6'd3:    d_rdata = {24'b0, gpio_out};
        6'd4:    d_rdata = {24'b0, gpio_in};
        6'd5:    d_rdata = cycles;
        default: d_rdata = 32'b0;
      endcase
    end
  end

  wire unused = &{1'b0, rx_ferr};
endmodule

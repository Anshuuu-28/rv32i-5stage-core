module uart_rx (
  input  logic       clk,
  input  logic       rst,
  input  logic       tick16,
  input  logic       rx,
  output logic       valid,       // one-cycle pulse
  output logic [7:0] data,
  output logic       frame_err    // valid with stop bit low
);
  typedef enum logic [2:0] {IDLE, START, DATA, STOP, RECOVER} state_t;
  state_t state;

  logic rx_s1, rx_s2;
  logic [3:0] ticks;
  logic [2:0] bit_idx;
  logic [7:0] shreg;

  always_ff @(posedge clk) {rx_s2, rx_s1} <= {rx_s1, rx};

  always_ff @(posedge clk) begin
    valid <= 1'b0;
    frame_err <= 1'b0;
    if (rst) begin
      state <= IDLE; ticks <= '0; bit_idx <= '0; shreg <= '0; data <= '0;
      rx_s1 <= 1'b1; rx_s2 <= 1'b1;
    end else begin
      case (state)
        IDLE: begin
          ticks <= '0;
          if (!rx_s2) state <= START;
        end
        START: if (tick16) begin           // verify the start bit at mid-bit
          if (ticks == 4'd7) begin
            ticks <= '0;
            if (!rx_s2) begin state <= DATA; bit_idx <= '0; end
            else        state <= IDLE;
          end else ticks <= ticks + 1'b1;
        end
        DATA: if (tick16) begin
          ticks <= ticks + 1'b1;
          if (ticks == 4'd15) begin
            shreg <= {rx_s2, shreg[7:1]};
            if (bit_idx == 3'd7) state <= STOP;
            else bit_idx <= bit_idx + 1'b1;
          end
        end
        STOP: if (tick16) begin
          ticks <= ticks + 1'b1;
          if (ticks == 4'd15) begin
            data <= shreg; valid <= 1'b1; frame_err <= !rx_s2;
            state <= rx_s2 ? IDLE : RECOVER;   // wait for the line to return high after a frame error
          end
        end
        RECOVER: if (rx_s2) state <= IDLE;
        default: state <= IDLE;
      endcase
    end
  end
endmodule

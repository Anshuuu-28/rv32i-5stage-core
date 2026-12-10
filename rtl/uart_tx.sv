module uart_tx (
  input  logic       clk,
  input  logic       rst,
  input  logic       tick16,
  input  logic       valid,
  input  logic [7:0] data,
  output logic       ready,   // idle, can accept data
  output logic       tx
);
  typedef enum logic [1:0] {IDLE, START, DATA, STOP} state_t;
  state_t state;

  logic [3:0] ticks;
  logic [2:0] bit_idx;
  logic [7:0] shreg;

  assign ready = (state == IDLE);

  always_ff @(posedge clk) begin
    if (rst) begin
      state <= IDLE; tx <= 1'b1; ticks <= '0; bit_idx <= '0; shreg <= '0;
    end else begin
      case (state)
        IDLE: begin
          tx <= 1'b1;
          if (valid) begin
            shreg <= data; ticks <= '0; state <= START; tx <= 1'b0;
          end
        end
        START: if (tick16) begin
          ticks <= ticks + 1'b1;
          if (ticks == 4'd15) begin
            state <= DATA; bit_idx <= '0; tx <= shreg[0]; shreg <= {1'b0, shreg[7:1]};
          end
        end
        DATA: if (tick16) begin
          ticks <= ticks + 1'b1;
          if (ticks == 4'd15) begin
            if (bit_idx == 3'd7) begin
              state <= STOP; tx <= 1'b1;
            end else begin
              bit_idx <= bit_idx + 1'b1; tx <= shreg[0]; shreg <= {1'b0, shreg[7:1]};
            end
          end
        end
        STOP: if (tick16) begin
          ticks <= ticks + 1'b1;
          if (ticks == 4'd15) state <= IDLE;
        end
      endcase
    end
  end
endmodule

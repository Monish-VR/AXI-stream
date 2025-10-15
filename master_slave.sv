
module axis_master(
  input  bit        clk,
  input  bit        rst,
  input  logic [7:0]  in_data,
  input  logic        in_data_valid,
  input  logic        tready,
  output logic        tvalid,
  output logic [31:0] tdata,
  output logic        tlast,
  output logic [3:0]  tkeep
);

  typedef enum logic [1:0] {
    IDLE,
    COLLECT_BYTES,
    SEND_PACKET
  } state_t;

  state_t state, next_state;

  logic [31:0] data_buffer;
  logic [1:0]  byte_count;
  logic [31:0] tdata_reg;
  logic        tlast_reg;
  logic [3:0]  tkeep_reg;

  always_comb begin
    next_state = state;
    tvalid     = 1'b0;

    case (state)
      IDLE: begin
        if (in_data_valid) begin
          next_state = COLLECT_BYTES;
        end
      end

      COLLECT_BYTES: begin
        if (in_data_valid && byte_count == 2'd3) begin
          next_state = SEND_PACKET;
        end
      end
      
      SEND_PACKET: begin
        tvalid = 1'b1;
        if (tvalid && tready) begin
          next_state = IDLE;
        end
      end
    endcase
  end
  assign tdata = tdata_reg;
  assign tlast = tlast_reg;
  assign tkeep = tkeep_reg;

  always_ff @(posedge clk) begin
    if (rst) begin
      state       <= IDLE;
      byte_count  <= 2'd0;
      data_buffer <= 32'd0;
      tdata_reg   <= 32'd0;
      tlast_reg   <= 1'b0;
      tkeep_reg   <= 4'b0;
    end else begin
      state <= next_state;
      if (next_state == IDLE) begin
        byte_count <= 2'd0;
      end else if (in_data_valid) begin
        if (state == IDLE || state == COLLECT_BYTES) begin
           byte_count <= byte_count + 1;
        end
      end
      if (in_data_valid) begin
        data_buffer <= {data_buffer[23:0], in_data};
      end
      if (state == COLLECT_BYTES && byte_count == 2'd3 && in_data_valid) begin
        tdata_reg <= {data_buffer[23:0], in_data};
        tlast_reg <= 1'b1;
      end else if (tvalid && tready) begin
        tlast_reg <= 1'b0;
      end
    end
  end

endmodule


module axis_slave(
  input  bit        clk,
  input  bit        rst,
  input  logic        tvalid,
  input  logic [31:0] tdata,
  input  logic        tlast,
  input  logic [3:0]  tkeep,
  output logic        tready
);

  logic [31:0] received_data_reg;
  logic [1:0]  busy_counter;
  logic        tready_reg;

  assign tready = tready_reg;

  always_ff @(posedge clk) begin
    if (rst) begin
      received_data_reg <= 32'd0;
      tready_reg          <= 1'b1; 
      busy_counter        <= 2'd0;
    end else begin
      tready_reg <= (busy_counter == 2'd0);

      if (busy_counter != 2'd0) begin
        busy_counter <= busy_counter - 1;
      end

      if (tvalid && tready_reg) begin
        received_data_reg <= tdata;
        tready_reg <= 1'b0;
        busy_counter <= 2'd2;
      end
    end
  end

endmodule

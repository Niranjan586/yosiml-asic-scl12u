`timescale 1ns/1ps
module uart_rx #(
    parameter CLKS_PER_BIT = 1042
)
(
    input wire clk,
    input wire rst_n,
    input wire rx,

    output reg [7:0] rx_data,
    output reg rx_valid,
    output reg framing_error
);

    // UART receiver states
    localparam IDLE  = 2'b00;
    localparam START = 2'b01;
    localparam DATA  = 2'b10;
    localparam STOP  = 2'b11;

    localparam HALF_BIT = CLKS_PER_BIT / 2;

    reg [1:0] state;
    reg [15:0] clk_count;
    reg [2:0] bit_index;

    // Two-stage synchronizer for asynchronous UART input
    reg rx_sync_1;
    reg rx_sync_2;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_sync_1 <= 1'b1;
            rx_sync_2 <= 1'b1;
        end
        else begin
            rx_sync_1 <= rx;
            rx_sync_2 <= rx_sync_1;
        end
    end

    // UART receiver state machine
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= IDLE;
            clk_count     <= 16'd0;
            bit_index     <= 3'd0;
            rx_data       <= 8'd0;
            rx_valid      <= 1'b0;
            framing_error <= 1'b0;
        end
        else begin

            // Default: output flags are one-clock pulses
            rx_valid      <= 1'b0;
            framing_error <= 1'b0;

            case (state)

                // Wait for UART start bit
                IDLE: begin
                    clk_count <= 16'd0;
                    bit_index <= 3'd0;

                    if (rx_sync_2 == 1'b0)
                        state <= START;
                end

                // Verify start bit at its midpoint
                START: begin
                    if (clk_count == HALF_BIT - 1) begin
                        clk_count <= 16'd0;

                        if (rx_sync_2 == 1'b0)
                            state <= DATA;
                        else
                            state <= IDLE;
                    end
                    else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                // Receive eight data bits (LSB first)
                DATA: begin
                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count <= 16'd0;

                        rx_data[bit_index] <= rx_sync_2;

                        if (bit_index == 3'd7) begin
                            bit_index <= 3'd0;
                            state <= STOP;
                        end
                        else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end
                    else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                // Verify stop bit
                STOP: begin
                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count <= 16'd0;
                        state <= IDLE;

                        if (rx_sync_2 == 1'b1)
                            rx_valid <= 1'b1;
                        else
                            framing_error <= 1'b1;
                    end
                    else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                default: begin
                    state <= IDLE;
                    clk_count <= 16'd0;
                end

            endcase
        end
    end

endmodule

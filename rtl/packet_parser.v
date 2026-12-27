`timescale 1ns/1ps

module packet_parser (
    input wire clk,
    input wire rst_n,

    input wire [7:0] rx_data,
    input wire rx_valid,

    output reg signed [8:0] temperature,
    output reg temperature_valid,
    output reg packet_error
);

    // FSM states
    localparam WAIT_START    = 2'b00;
    localparam WAIT_MSB      = 2'b01;
    localparam WAIT_LSB      = 2'b10;
    localparam WAIT_CHECKSUM = 2'b11;

    reg [1:0] state;

    // Temporary packet storage
    reg [7:0] temp_msb;
    reg [7:0] temp_lsb;

    // Reconstructed signed 16-bit temperature
    wire signed [15:0] temp_word;

    assign temp_word = {temp_msb, temp_lsb};

    // Check whether the value fits in signed 9-bit range
    wire range_valid;

    assign range_valid =
        (temp_word[15:9] == {7{temp_word[8]}});

    // Packet parser FSM
    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin
            state             <= WAIT_START;
            temp_msb          <= 8'd0;
            temp_lsb          <= 8'd0;
            temperature       <= 9'sd0;
            temperature_valid <= 1'b0;
            packet_error      <= 1'b0;
        end

        else begin

            // Default pulse outputs
            temperature_valid <= 1'b0;
            packet_error      <= 1'b0;

            if (rx_valid) begin

                case (state)

                    // Detect packet start marker
                    WAIT_START: begin

                        if (rx_data == 8'hA5)
                            state <= WAIT_MSB;

                    end

                    // Receive temperature MSB
                    WAIT_MSB: begin

                        temp_msb <= rx_data;
                        state <= WAIT_LSB;

                    end

                    // Receive temperature LSB
                    WAIT_LSB: begin

                        temp_lsb <= rx_data;
                        state <= WAIT_CHECKSUM;

                    end

                    // Validate checksum and temperature
                    WAIT_CHECKSUM: begin

                        state <= WAIT_START;

                        // Check XOR checksum
                        if (rx_data == (8'hA5 ^
                                        temp_msb ^
                                        temp_lsb)) begin

                            // Check signed 9-bit range
                            if (range_valid) begin

                                temperature <= temp_word[8:0];
                                temperature_valid <= 1'b1;

                            end

                            else begin
                                packet_error <= 1'b1;
                            end

                        end

                        else begin
                            packet_error <= 1'b1;
                        end

                    end

                    default: begin
                        state <= WAIT_START;
                    end

                endcase

            end

        end

    end

endmodule

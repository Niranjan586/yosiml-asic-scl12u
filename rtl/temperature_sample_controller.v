`timescale 1ns/1ps

module temperature_sample_controller #(
    parameter SAMPLE_INTERVAL_CYCLES = 100000000
)(
    input wire clk,
    input wire rst_n,

    input wire signed [8:0] temperature,
    input wire temperature_valid,

    output reg signed [8:0] T1,
    output reg signed [8:0] T2,
    output reg signed [8:0] T3,
    output reg signed [8:0] T4,
    output reg signed [8:0] T5,

    output reg batch_ready
);

    // Sample counter:
    // 0 = Waiting for first sample
    // 1 = Waiting for T2
    // 2 = Waiting for T3
    // 3 = Waiting for T4
    // 4 = Waiting for T5

    reg [2:0] sample_count;

    // Sampling interval timer
    reg [26:0] timer_count;

    // Indicates that the sampling interval has expired
    // and the controller is waiting for a valid packet.
    reg sample_due;


    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            T1 <= 9'sd0;
            T2 <= 9'sd0;
            T3 <= 9'sd0;
            T4 <= 9'sd0;
            T5 <= 9'sd0;

            sample_count <= 3'd0;
            timer_count <= 27'd0;

            sample_due <= 1'b0;
            batch_ready <= 1'b0;

        end

        else begin

            // Default: batch_ready is a one-cycle pulse.
            batch_ready <= 1'b0;


            // ------------------------------------------------
            // FIRST SAMPLE: Accept T1 immediately
            // ------------------------------------------------

            if (sample_count == 3'd0) begin

                if (temperature_valid) begin

                    T1 <= temperature;

                    sample_count <= 3'd1;
                    timer_count <= 27'd0;
                    sample_due <= 1'b0;

                end

            end


            // ------------------------------------------------
            // WAIT FOR NEXT SAMPLING INTERVAL
            // ------------------------------------------------

            else if (!sample_due) begin

                // Accept a valid sample exactly at the
                // timer boundary.

                if (temperature_valid &&
                    (timer_count == SAMPLE_INTERVAL_CYCLES - 1)) begin

                    case (sample_count)

                        3'd1: T2 <= temperature;
                        3'd2: T3 <= temperature;
                        3'd3: T4 <= temperature;
                        3'd4: T5 <= temperature;

                        default: begin
                            // Ignore invalid sample counter values.
                        end

                    endcase


                    // Fifth sample completes the batch.
                    if (sample_count == 3'd4) begin

                        sample_count <= 3'd0;
                        timer_count <= 27'd0;
                        sample_due <= 1'b0;

                        batch_ready <= 1'b1;

                    end

                    else begin

                        sample_count <= sample_count + 1'b1;

                        timer_count <= 27'd0;
                        sample_due <= 1'b0;

                    end

                end


                // Interval expired, but no valid packet arrived.
                else if (timer_count == SAMPLE_INTERVAL_CYCLES - 1) begin

                    sample_due <= 1'b1;

                end


                // Continue counting.
                else begin

                    timer_count <= timer_count + 1'b1;

                end

            end


            // ------------------------------------------------
            // WAIT INDEFINITELY FOR A MISSING PACKET
            // ------------------------------------------------

            else if (temperature_valid) begin

                case (sample_count)

                    3'd1: T2 <= temperature;
                    3'd2: T3 <= temperature;
                    3'd3: T4 <= temperature;
                    3'd4: T5 <= temperature;

                    default: begin
                        // Ignore invalid sample counter values.
                    end

                endcase


                // Fifth sample completes the batch.
                if (sample_count == 3'd4) begin

                    sample_count <= 3'd0;
                    timer_count <= 27'd0;
                    sample_due <= 1'b0;

                    batch_ready <= 1'b1;

                end

                else begin

                    sample_count <= sample_count + 1'b1;

                    timer_count <= 27'd0;
                    sample_due <= 1'b0;

                end

            end

        end

    end

endmodule

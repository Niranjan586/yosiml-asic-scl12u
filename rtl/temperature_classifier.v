`timescale 1ns/1ps

module temperature_classifier (

    input wire clk,
    input wire rst_n,
    input wire batch_ready,

    input wire signed [8:0] T1,
    input wire signed [8:0] T2,
    input wire signed [8:0] T3,
    input wire signed [8:0] T4,
    input wire signed [8:0] T5,

    output reg [2:0] result_code,
    output reg result_valid,

    output reg signed [8:0] min_temp,
    output reg signed [8:0] max_temp

);

    localparam COLD         = 3'b000;
    localparam NORMAL       = 3'b001;
    localparam HOT          = 3'b010;
    localparam VERY_HOT     = 3'b011;
    localparam ABNORMAL     = 3'b100;
    localparam SENSOR_FAULT = 3'b101;

    // Combinational calculation variables
    reg signed [8:0] min_calc;
    reg signed [8:0] max_calc;

    reg negative_calc;
    reg all_zero_calc;

    // Calculate minimum, maximum and status flags
    always @(*) begin

        min_calc = T1;
        max_calc = T1;

        negative_calc =
            (T1 < 0) || (T2 < 0) ||
            (T3 < 0) || (T4 < 0) ||
            (T5 < 0);

        all_zero_calc =
            (T1 == 0) && (T2 == 0) &&
            (T3 == 0) && (T4 == 0) &&
            (T5 == 0);

        if (T2 < min_calc)
            min_calc = T2;

        if (T2 > max_calc)
            max_calc = T2;

        if (T3 < min_calc)
            min_calc = T3;

        if (T3 > max_calc)
            max_calc = T3;

        if (T4 < min_calc)
            min_calc = T4;

        if (T4 > max_calc)
            max_calc = T4;

        if (T5 < min_calc)
            min_calc = T5;

        if (T5 > max_calc)
            max_calc = T5;

    end

    // Sequential classification
    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            result_code  <= COLD;
            result_valid <= 1'b0;

            min_temp <= 9'sd0;
            max_temp <= 9'sd0;

        end

        else begin

            result_valid <= 1'b0;

            if (batch_ready) begin

                min_temp <= min_calc;
                max_temp <= max_calc;

                if (negative_calc)
                    result_code <= ABNORMAL;

                else if (all_zero_calc)
                    result_code <= SENSOR_FAULT;

                else if (max_calc <= 9'sd10)
                    result_code <= COLD;

                else if (max_calc <= 9'sd40)
                    result_code <= NORMAL;

                else if (min_calc <= 9'sd99)
                    result_code <= HOT;

                else
                    result_code <= VERY_HOT;

                result_valid <= 1'b1;

            end

        end

    end

endmodule

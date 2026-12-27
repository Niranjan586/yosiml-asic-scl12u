
`timescale 1ns/1ps

module yosiml_top #(
    parameter CLKS_PER_BIT = 1042,
    parameter SAMPLE_INTERVAL_CYCLES = 100000000
)(
    input wire clk,
    input wire rst_n,
    input wire uart_rx,

    output wire [2:0] result_code,
    output wire result_valid,

    output wire framing_error,
    output wire packet_error,

    output wire uart_tx
);

    // UART receiver signals
    wire [7:0] rx_data;
    wire rx_valid;

    // Temperature signals
    wire signed [8:0] temperature;
    wire temperature_valid;

    // Five temperature samples
    wire signed [8:0] T1, T2, T3, T4, T5;
    wire batch_ready;

    // Minimum and maximum temperatures
    wire signed [8:0] min_temp;
    wire signed [8:0] max_temp;


    // 1. UART RECEIVER

    uart_rx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) UART_RX_UNIT (
        .clk(clk),
        .rst_n(rst_n),
        .rx(uart_rx),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .framing_error(framing_error)
    );


    // 2. PACKET PARSER

    packet_parser PACKET_PARSER_UNIT (
        .clk(clk),
        .rst_n(rst_n),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .temperature(temperature),
        .temperature_valid(temperature_valid),
        .packet_error(packet_error)
    );


    // 3. TEMPERATURE SAMPLE CONTROLLER

    temperature_sample_controller #(
        .SAMPLE_INTERVAL_CYCLES(SAMPLE_INTERVAL_CYCLES)
    ) SAMPLE_CONTROLLER_UNIT (
        .clk(clk),
        .rst_n(rst_n),
        .temperature(temperature),
        .temperature_valid(temperature_valid),
        .T1(T1),
        .T2(T2),
        .T3(T3),
        .T4(T4),
        .T5(T5),
        .batch_ready(batch_ready)
    );


    // 4. TEMPERATURE CLASSIFIER

    temperature_classifier CLASSIFIER_UNIT (
        .clk(clk),
        .rst_n(rst_n),
        .batch_ready(batch_ready),

        .T1(T1),
        .T2(T2),
        .T3(T3),
        .T4(T4),
        .T5(T5),

        .result_code(result_code),
        .result_valid(result_valid),

        .min_temp(min_temp),
        .max_temp(max_temp)
    );


    // 5. DISPLAY FORMATTER AND UART TRANSMITTER

    /* verilator lint_off PINCONNECTEMPTY */

    display_formatter #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) DISPLAY_FORMATTER_UNIT (
        .clk(clk),
        .rst_n(rst_n),

        .batch_valid(result_valid),

        .T1(T1),
        .T2(T2),
        .T3(T3),
        .T4(T4),
        .T5(T5),

        .min_temp(min_temp),
        .max_temp(max_temp),

        .result_code(result_code),

        .tx(uart_tx),
        .busy(),
        .packet_done()
    );

    /* verilator lint_on PINCONNECTEMPTY */

endmodule


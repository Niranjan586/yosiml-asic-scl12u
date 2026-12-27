`timescale 1ns/1ps

module yosiml_threshold_tb;

    reg clk;
    reg rst_n;
    reg uart_rx;

    wire [2:0] result_code;
    wire result_valid;
    wire framing_error;
    wire packet_error;

    integer pass_count;
    integer fail_count;

    localparam BIT_PERIOD_NS = 800;

    // Expected classification codes
    localparam COLD      = 3'b000;
    localparam NORMAL    = 3'b001;
    localparam HOT       = 3'b010;
    localparam VERY_HOT  = 3'b011;

    // --------------------------------
    // YosiML TOP MODULE
    // --------------------------------

    yosiml_top #(
        .CLKS_PER_BIT(8),
        .SAMPLE_INTERVAL_CYCLES(400)
    ) DUT (
        .clk(clk),
        .rst_n(rst_n),
        .uart_rx(uart_rx),
        .result_code(result_code),
        .result_valid(result_valid),
        .framing_error(framing_error),
        .packet_error(packet_error)
    );

    // --------------------------------
    // CLOCK GENERATION
    // --------------------------------

    initial begin
        clk = 0;
        forever #50 clk = ~clk;
    end

    // --------------------------------
    // UART BYTE TRANSMISSION
    // --------------------------------

    task send_uart_byte;
        input [7:0] data;
        integer i;

        begin
            uart_rx = 0;
            #(BIT_PERIOD_NS);

            for (i = 0; i < 8; i = i + 1) begin
                uart_rx = data[i];
                #(BIT_PERIOD_NS);
            end

            uart_rx = 1;
            #(BIT_PERIOD_NS);
        end
    endtask

    // --------------------------------
    // SEND TEMPERATURE PACKET
    // --------------------------------

    task send_temperature;
        input integer value;

        reg [15:0] word;
        reg [7:0] checksum;

        begin
            word = value;
            checksum = 8'hA5 ^ word[15:8] ^ word[7:0];

            send_uart_byte(8'hA5);
            send_uart_byte(word[15:8]);
            send_uart_byte(word[7:0]);
            send_uart_byte(checksum);
        end
    endtask

    // --------------------------------
    // WAIT FOR SAMPLING INTERVAL
    // --------------------------------

    task wait_sample_interval;
        begin
            repeat(400) @(posedge clk);
            #1;
        end
    endtask

    // --------------------------------
    // RESET DUT
    // --------------------------------

    task reset_dut;
        begin
            @(negedge clk);
            rst_n = 0;
            uart_rx = 1;

            repeat(4) @(negedge clk);

            rst_n = 1;

            repeat(2) @(negedge clk);
        end
    endtask

    // --------------------------------
    // RUN ONE THRESHOLD TEST
    // --------------------------------

    task run_case;
        input integer case_id;
        input integer temperature_value;
        input [2:0] expected_code;

        begin
            reset_dut();

            // Five identical temperature readings
            send_temperature(temperature_value);
            wait_sample_interval();

            send_temperature(temperature_value);
            wait_sample_interval();

            send_temperature(temperature_value);
            wait_sample_interval();

            send_temperature(temperature_value);
            wait_sample_interval();

            send_temperature(temperature_value);

            // Wait for classification
            wait(result_valid === 1'b1);
            #1;

            if (result_code === expected_code) begin
                $display(
                    "CASE %0d: PASS | Temperature = %0d | Result = %b",
                    case_id, temperature_value, result_code
                );

                pass_count = pass_count + 1;
            end
            else begin
                $display(
                    "CASE %0d: FAIL | Temperature = %0d | Expected = %b | Actual = %b",
                    case_id, temperature_value, expected_code, result_code
                );

                fail_count = fail_count + 1;
            end

            if (framing_error || packet_error) begin
                $display("CASE %0d: FAIL | Communication error", case_id);
                fail_count = fail_count + 1;
            end
        end
    endtask

    // --------------------------------
    // MAIN TEST
    // --------------------------------

    initial begin

        pass_count = 0;
        fail_count = 0;

        rst_n = 0;
        uart_rx = 1;

        $dumpfile("sim/yosiml_threshold.vcd");
        $dumpvars(0, yosiml_threshold_tb);

        repeat(5) @(negedge clk);
        rst_n = 1;

        $display("\n======================================");
        $display(" YosiML THRESHOLD BOUNDARY TEST");
        $display("======================================");

        // Boundary 1: 10°C -> COLD
        run_case(1, 10, COLD);

        // Boundary 2: 11°C -> NORMAL
        run_case(2, 11, NORMAL);

        // Boundary 3: 40°C -> NORMAL
        run_case(3, 40, NORMAL);

        // Boundary 4: 41°C -> HOT
        run_case(4, 41, HOT);

        // Boundary 5: 99°C -> HOT
        run_case(5, 99, HOT);

        // Boundary 6: 100°C -> VERY HOT
        run_case(6, 100, VERY_HOT);

        // --------------------------------
        // TEST SUMMARY
        // --------------------------------

        $display("\n======================================");
        $display(" THRESHOLD TEST SUMMARY");
        $display("======================================");

        $display("Passed: %0d", pass_count);
        $display("Failed: %0d", fail_count);

        if (fail_count == 0)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");

        $display("======================================");

        $finish;
    end

    // --------------------------------
    // TIMEOUT PROTECTION
    // --------------------------------

    initial begin
        #100000000;
        $display("ERROR: Simulation timeout");
        $finish;
    end

endmodule

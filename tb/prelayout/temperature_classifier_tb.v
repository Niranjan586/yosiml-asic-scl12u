`timescale 1ns/1ps

module temperature_classifier_tb;

    reg clk;
    reg rst_n;
    reg batch_ready;

    reg signed [8:0] T1;
    reg signed [8:0] T2;
    reg signed [8:0] T3;
    reg signed [8:0] T4;
    reg signed [8:0] T5;

    wire [2:0] result_code;
    wire result_valid;

    integer pass_count;
    integer fail_count;

    // Classification encoding
    localparam COLD         = 3'b000;
    localparam NORMAL       = 3'b001;
    localparam HOT          = 3'b010;
    localparam VERY_HOT     = 3'b011;
    localparam ABNORMAL     = 3'b100;
    localparam SENSOR_FAULT = 3'b101;

    // Device Under Test
    temperature_classifier uut (
        .clk(clk),
        .rst_n(rst_n),
        .batch_ready(batch_ready),

        .T1(T1),
        .T2(T2),
        .T3(T3),
        .T4(T4),
        .T5(T5),

        .result_code(result_code),
        .result_valid(result_valid)
    );

    // 10 MHz clock
    initial begin
        clk = 0;
        forever #50 clk = ~clk;
    end

    // Apply five samples and classify
    task run_test;

        input signed [8:0] a;
        input signed [8:0] b;
        input signed [8:0] c;
        input signed [8:0] d;
        input signed [8:0] e;

        input [2:0] expected;
        input [8*40-1:0] test_name;

        begin

            @(negedge clk);

            T1 = a;
            T2 = b;
            T3 = c;
            T4 = d;
            T5 = e;

            batch_ready = 1'b1;

            @(posedge clk);
            #2;

            if (result_valid &&
                result_code === expected) begin

                $display("PASS: %0s | Code = %b",
                         test_name, result_code);

                pass_count = pass_count + 1;

            end
            else begin

                $display("FAIL: %0s | Expected = %b, Got = %b",
                         test_name, expected, result_code);

                fail_count = fail_count + 1;

            end

            @(negedge clk);
            batch_ready = 1'b0;

        end

    endtask

    // Main test sequence
    initial begin

        rst_n = 0;
        batch_ready = 0;

        T1 = 0;
        T2 = 0;
        T3 = 0;
        T4 = 0;
        T5 = 0;

        pass_count = 0;
        fail_count = 0;

        $dumpfile("temperature_classifier.vcd");
        $dumpvars(0, temperature_classifier_tb);

        // Reset
        repeat (5) @(negedge clk);
        rst_n = 1;

        // =================================
        // BASIC CLASSIFICATION TESTS
        // =================================

        $display("\n--- BASIC CLASSIFICATION TESTS ---");

        run_test(
            5, 8, 9, 7, 10,
            COLD,
            "COLD classification"
        );

        run_test(
            25, 30, 35, 38, 40,
            NORMAL,
            "NORMAL classification"
        );

        run_test(
            45, 50, 55, 60, 65,
            HOT,
            "HOT classification"
        );

        run_test(
            100, 110, 120, 130, 140,
            VERY_HOT,
            "VERY HOT classification"
        );

        run_test(
            25, -5, 30, 35, 40,
            ABNORMAL,
            "Negative sample ABNORMAL"
        );

        run_test(
            0, 0, 0, 0, 0,
            SENSOR_FAULT,
            "All-zero SENSOR FAULT"
        );

        // =================================
        // THRESHOLD BOUNDARY TESTS
        // =================================

        $display("\n--- THRESHOLD BOUNDARY TESTS ---");

        // Maximum = 10
        run_test(
            5, 8, 9, 7, 10,
            COLD,
            "Boundary maximum 10"
        );

        // Maximum = 11
        run_test(
            5, 8, 9, 7, 11,
            NORMAL,
            "Boundary maximum 11"
        );

        // Maximum = 40
        run_test(
            25, 30, 35, 38, 40,
            NORMAL,
            "Boundary maximum 40"
        );

        // Maximum = 41
        run_test(
            25, 30, 35, 38, 41,
            HOT,
            "Boundary maximum 41"
        );

        // Minimum = 99, maximum > 40
        run_test(
            99, 105, 110, 115, 120,
            HOT,
            "Boundary minimum 99"
        );

        // Minimum = 100, maximum > 40
        run_test(
            100, 105, 110, 115, 120,
            VERY_HOT,
            "Boundary minimum 100"
        );

        // =================================
        // FINAL SUMMARY
        // =================================

        $display("\n================================");
        $display(" TEMPERATURE CLASSIFIER SUMMARY");
        $display("================================");

        $display("Total tests : %0d",
                 pass_count + fail_count);

        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count == 0)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");

        $display("================================\n");

        $finish;

    end

endmodule

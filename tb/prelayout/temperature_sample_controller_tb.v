`timescale 1ns/1ps

module temperature_sample_controller_tb;

    reg clk;
    reg rst_n;

    reg signed [8:0] temperature;
    reg temperature_valid;

    wire signed [8:0] T1;
    wire signed [8:0] T2;
    wire signed [8:0] T3;
    wire signed [8:0] T4;
    wire signed [8:0] T5;

    wire batch_ready;

    integer pass_count;
    integer fail_count;

    // =====================================
    // DEVICE UNDER TEST
    // =====================================

    temperature_sample_controller #(
        .SAMPLE_INTERVAL_CYCLES(10)
    ) uut (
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

    // =====================================
    // CLOCK GENERATION
    // =====================================

    initial begin
        clk = 1'b0;
        forever #50 clk = ~clk;
    end

    // =====================================
    // APPLY TEMPERATURE READING
    // =====================================

    task send_reading;
        input signed [8:0] value;
        input valid;

        begin
            @(negedge clk);

            temperature = value;
            temperature_valid = valid;

            @(negedge clk);

            temperature_valid = 1'b0;

            #1;
        end
    endtask

    // =====================================
    // WAIT FOR 10-CYCLE INTERVAL
    // =====================================

    task wait_interval;
        begin
            repeat (10)
                @(posedge clk);

            #1;
        end
    endtask

    // =====================================
    // CHECK TEMPERATURE REGISTER
    // =====================================

    task check_sample;
        input signed [8:0] actual;
        input signed [8:0] expected;
        input [8*40-1:0] test_name;

        begin
            if (actual === expected) begin

                $display("PASS: %0s | Value = %0d",
                         test_name, actual);

                pass_count = pass_count + 1;

            end
            else begin

                $display("FAIL: %0s | Expected = %0d, Got = %0d",
                         test_name, expected, actual);

                fail_count = fail_count + 1;

            end
        end
    endtask

    // =====================================
    // MAIN TEST SEQUENCE
    // =====================================

    initial begin

        rst_n = 1'b0;

        temperature = 9'sd0;
        temperature_valid = 1'b0;

        pass_count = 0;
        fail_count = 0;

        $dumpfile("temperature_sample_controller.vcd");
        $dumpvars(0, temperature_sample_controller_tb);

        // Reset
        repeat (5) @(negedge clk);

        rst_n = 1'b1;

        // =================================
        // TEST 1: FIRST SAMPLE
        // =================================

        $display("\nTEST 1: First temperature sample");

        send_reading(9'sd25, 1'b1);

        check_sample(T1, 9'sd25, "T1 stores +25");

        // =================================
        // TEST 2: EARLY READING IGNORED
        // =================================

        $display("\nTEST 2: Early reading before interval");

        send_reading(9'sd30, 1'b1);

        check_sample(T2, 9'sd0, "T2 remains unchanged");

        // =================================
        // TEST 3: SECOND SAMPLE
        // =================================

        $display("\nTEST 3: Second temperature sample");

        wait_interval();

        // Invalid reading must be ignored
        send_reading(9'sd35, 1'b0);

        check_sample(T2, 9'sd0, "Invalid reading ignored");

        // Valid reading
        send_reading(9'sd40, 1'b1);

        check_sample(T2, 9'sd40, "T2 stores +40");

        // =================================
        // TEST 4: THIRD SAMPLE
        // =================================

        $display("\nTEST 4: Third temperature sample");

        wait_interval();

        send_reading(9'sd50, 1'b1);

        check_sample(T3, 9'sd50, "T3 stores +50");

        // =================================
        // TEST 5: FOURTH SAMPLE
        // =================================

        $display("\nTEST 5: Fourth temperature sample");

        wait_interval();

        send_reading(9'sd60, 1'b1);

        check_sample(T4, 9'sd60, "T4 stores +60");

        // =================================
        // TEST 6: FIFTH SAMPLE
        // =================================

        $display("\nTEST 6: Fifth temperature sample");

        wait_interval();

        send_reading(-9'sd10, 1'b1);

        check_sample(T5, -9'sd10, "T5 stores -10");

        // Check batch completion
        if (batch_ready === 1'b1) begin

            $display("PASS: Batch completion signal asserted");

            pass_count = pass_count + 1;

        end
        else begin

            $display("FAIL: Batch completion signal not asserted");

            fail_count = fail_count + 1;

        end

        // =================================
        // TEST 7: NEXT BATCH STARTS
        // =================================

        $display("\nTEST 7: Next batch initialization");

        send_reading(9'sd75, 1'b1);

        check_sample(T1, 9'sd75, "Next batch stores T1");

        // =================================
        // FINAL SUMMARY
        // =================================

        $display("\n================================");
        $display(" SAMPLE CONTROLLER TEST SUMMARY");
        $display("================================");

        $display("Passed: %0d", pass_count);
        $display("Failed: %0d", fail_count);

        $display("================================");

        if (fail_count == 0)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");

        $display("================================\n");

        $finish;

    end

endmodule

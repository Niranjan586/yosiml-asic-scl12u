`timescale 1ns/1ps

module temperature_sample_reset_tb;

    reg clk;
    reg rst_n;
    reg signed [8:0] temperature;
    reg temperature_valid;

    wire signed [8:0] T1, T2, T3, T4, T5;
    wire batch_ready;

    integer pass_count;
    integer fail_count;

    temperature_sample_controller #(
        .SAMPLE_INTERVAL_CYCLES(4)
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

    // Clock generation
    initial begin
        clk = 0;
        forever #50 clk = ~clk;
    end

    // Send temperature reading
    task send_reading;
        input signed [8:0] value;
        begin
            @(negedge clk);
            temperature = value;
            temperature_valid = 1;

            @(posedge clk);
            #1;
            temperature_valid = 0;
        end
    endtask

    // Check a register
    task check_sample;
        input signed [8:0] actual;
        input signed [8:0] expected;
        input [8*45-1:0] test_name;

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

    initial begin

        pass_count = 0;
        fail_count = 0;

        rst_n = 0;
        temperature = 0;
        temperature_valid = 0;

        $dumpfile("temperature_sample_reset.vcd");
        $dumpvars(0, temperature_sample_reset_tb);

        // Initial reset
        repeat (3) @(negedge clk);
        rst_n = 1;

        // TEST 1: Store first sample
        $display("\nTEST 1: Store first sample");

        send_reading(9'sd25);
        check_sample(T1, 9'sd25, "T1 stores 25");

        // Wait for next sampling interval
        repeat (4) @(posedge clk);
        #1;

        // TEST 2: Store second sample
        $display("\nTEST 2: Store second sample");

        send_reading(9'sd30);
        check_sample(T2, 9'sd30, "T2 stores 30");

        // TEST 3: Apply asynchronous reset
        $display("\nTEST 3: Reset during batch");

        #20;
        rst_n = 0;
        #1;

        check_sample(T1, 9'sd0, "T1 cleared");
        check_sample(T2, 9'sd0, "T2 cleared");
        check_sample(T3, 9'sd0, "T3 cleared");
        check_sample(T4, 9'sd0, "T4 cleared");
        check_sample(T5, 9'sd0, "T5 cleared");

        if (batch_ready === 1'b0) begin
            $display("PASS: batch_ready cleared");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: batch_ready not cleared");
            fail_count = fail_count + 1;
        end

        // Release reset
        repeat (2) @(negedge clk);
        rst_n = 1;

        // TEST 4: Fresh batch
        $display("\nTEST 4: Start fresh batch");

        send_reading(9'sd45);
        check_sample(T1, 9'sd45, "Fresh batch stores T1");

        check_sample(T2, 9'sd0, "Old T2 value remains cleared");

        // Final summary
        $display("\n================================");
        $display(" RESET TEST SUMMARY");
        $display("================================");

        $display("Passed: %0d", pass_count);
        $display("Failed: %0d", fail_count);

        if (fail_count == 0)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");

        $display("================================");

        $finish;
    end

endmodule

`timescale 1ns/1ps

module temperature_sample_boundary_tb;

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

    // Clock: 10 MHz
    initial begin
        clk = 0;
        forever #50 clk = ~clk;
    end

    initial begin

        pass_count = 0;
        fail_count = 0;

        rst_n = 0;
        temperature = 0;
        temperature_valid = 0;

        $dumpfile("temperature_sample_boundary.vcd");
        $dumpvars(0, temperature_sample_boundary_tb);

        // Reset
        repeat(3) @(negedge clk);
        rst_n = 1;

        // --------------------------------
        // TEST 1: Store first sample
        // --------------------------------

        @(negedge clk);
        temperature = 9'sd25;
        temperature_valid = 1;

        @(posedge clk);
        #1;
        temperature_valid = 0;

        if (T1 === 9'sd25) begin
            $display("PASS: T1 stores 25");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: T1 incorrect");
            fail_count = fail_count + 1;
        end

        // --------------------------------
        // Wait exactly 3 timer cycles
        // --------------------------------

        repeat(3) @(posedge clk);

        // --------------------------------
        // TEST 2: Send T2 at exact boundary
        // --------------------------------

        @(negedge clk);
        temperature = 9'sd30;
        temperature_valid = 1;

        @(posedge clk);
        #1;
        temperature_valid = 0;

        if (T2 === 9'sd30) begin
            $display("PASS: T2 accepted at exact timer boundary");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: T2 was not accepted at exact boundary");
            fail_count = fail_count + 1;
        end

        // --------------------------------
        // FINAL SUMMARY
        // --------------------------------

        $display("\n================================");
        $display(" TIMER BOUNDARY TEST SUMMARY");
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

`timescale 1ns/1ps

module temperature_sample_missing_packet_tb;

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

    // Send one valid reading
    task send_reading;
        input signed [8:0] value;
        begin
            @(negedge clk);
            temperature = value;
            temperature_valid = 1'b1;

            @(posedge clk);
            #1;
            temperature_valid = 1'b0;
        end
    endtask

    // Check register
    task check_sample;
        input signed [8:0] actual;
        input signed [8:0] expected;
        input [8*50-1:0] test_name;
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

        $dumpfile("temperature_sample_missing_packet.vcd");
        $dumpvars(0, temperature_sample_missing_packet_tb);

        // Reset
        repeat (3) @(negedge clk);
        rst_n = 1;

        // TEST 1: First sample
        $display("\nTEST 1: First temperature sample");

        send_reading(9'sd25);
        check_sample(T1, 9'sd25, "T1 stores 25");

        // TEST 2: Sampling interval expires without packet
        $display("\nTEST 2: Missing temperature packet");

        repeat (4) @(posedge clk);
        #1;

        check_sample(T2, 9'sd0,
                     "T2 remains unchanged while packet is missing");

        // Additional waiting cycles
        repeat (3) @(posedge clk);
        #1;

        check_sample(T2, 9'sd0,
                     "Controller continues waiting");

        // TEST 3: Delayed packet arrives
        $display("\nTEST 3: Delayed temperature packet");

        send_reading(9'sd30);

        check_sample(T2, 9'sd30,
                     "Delayed packet stored in T2");

        // TEST 4: Early packet after T2
        $display("\nTEST 4: Sampling timer restarts");

        send_reading(9'sd35);

        check_sample(T3, 9'sd0,
                     "Early T3 packet ignored");

        // Wait for next complete interval
        repeat (4) @(posedge clk);
        #1;

        // TEST 5: Next valid sample
        send_reading(9'sd40);

        check_sample(T3, 9'sd40,
                     "T3 accepted after new interval");

        // Final summary
        $display("\n================================");
        $display(" MISSING PACKET TEST SUMMARY");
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

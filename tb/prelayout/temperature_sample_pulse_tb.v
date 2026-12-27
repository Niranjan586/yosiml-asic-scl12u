`timescale 1ns/1ps

module temperature_sample_pulse_tb;

    reg clk;
    reg rst_n;
    reg signed [8:0] temperature;
    reg temperature_valid;

    wire signed [8:0] T1, T2, T3, T4, T5;
    wire batch_ready;

    integer pass_count;
    integer fail_count;
    integer pulse_width;

    temperature_sample_controller #(
        .SAMPLE_INTERVAL_CYCLES(4)
    ) uut (
        .clk(clk),
        .rst_n(rst_n),
        .temperature(temperature),
        .temperature_valid(temperature_valid),
        .T1(T1), .T2(T2), .T3(T3),
        .T4(T4), .T5(T5),
        .batch_ready(batch_ready)
    );

    initial begin
        clk = 0;
        forever #50 clk = ~clk;
    end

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

    task wait_interval;
        begin
            repeat(4) @(posedge clk);
            #1;
        end
    endtask

    initial begin

        pass_count = 0;
        fail_count = 0;
        pulse_width = 0;

        rst_n = 0;
        temperature = 0;
        temperature_valid = 0;

        $dumpfile("temperature_sample_pulse.vcd");
        $dumpvars(0, temperature_sample_pulse_tb);

        repeat(3) @(negedge clk);
        rst_n = 1;

        // Collect five samples
        send_reading(9'sd25);

        wait_interval();
        send_reading(9'sd26);

        wait_interval();
        send_reading(9'sd27);

        wait_interval();
        send_reading(9'sd28);

        wait_interval();
        send_reading(9'sd29);

        // Check pulse after fifth sample
        if (batch_ready === 1'b1) begin
            $display("PASS: batch_ready asserted after T5");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: batch_ready not asserted");
            fail_count = fail_count + 1;
        end

        // Measure pulse duration
        @(posedge clk);
        #1;

        if (batch_ready === 1'b0) begin
            $display("PASS: batch_ready returned LOW after one cycle");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: batch_ready remained HIGH");
            fail_count = fail_count + 1;
        end

        // Check it stays LOW
        repeat(3) begin
            @(posedge clk);
            #1;

            if (batch_ready === 1'b0) begin
                $display("PASS: batch_ready remains LOW");
                pass_count = pass_count + 1;
            end
            else begin
                $display("FAIL: Unexpected batch_ready HIGH");
                fail_count = fail_count + 1;
            end
        end

        $display("\n================================");
        $display(" BATCH READY PULSE TEST SUMMARY");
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

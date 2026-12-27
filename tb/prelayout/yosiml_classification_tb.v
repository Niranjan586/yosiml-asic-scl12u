`timescale 1ns/1ps

module yosiml_classification_tb;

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

    // 10 MHz clock
    initial begin
        clk = 0;
        forever #50 clk = ~clk;
    end

    // UART transmitter: 8N1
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

    // Send one temperature packet
    task send_temperature;
        input integer value;
        reg [15:0] word;
        reg [7:0] msb;
        reg [7:0] lsb;
        reg [7:0] checksum;
        begin
            word = value;
            msb = word[15:8];
            lsb = word[7:0];

            checksum = 8'hA5 ^ msb ^ lsb;

            send_uart_byte(8'hA5);
            send_uart_byte(msb);
            send_uart_byte(lsb);
            send_uart_byte(checksum);
        end
    endtask

    // Wait for sampling interval
    task wait_sample_interval;
        begin
            repeat(400) @(posedge clk);
            #1;
        end
    endtask

    // Reset DUT between test cases
    task reset_dut;
        begin
            @(negedge clk);
            rst_n = 0;
            uart_rx = 1;

            repeat(3) @(negedge clk);

            rst_n = 1;
            repeat(3) @(negedge clk);
        end
    endtask

    // Run one complete five-sample classification case
    task run_case;
        input integer case_id;
        input integer a, b, c, d, e;
        input [2:0] expected;

        begin
            reset_dut();

            send_temperature(a);
            wait_sample_interval();

            send_temperature(b);
            wait_sample_interval();

            send_temperature(c);
            wait_sample_interval();

            send_temperature(d);
            wait_sample_interval();

            send_temperature(e);

            wait(result_valid === 1'b1);
            #1;

            if (result_code === expected) begin
                $display("CASE %0d: PASS | Result = %b",
                         case_id, result_code);
                pass_count = pass_count + 1;
            end
            else begin
                $display("CASE %0d: FAIL | Expected = %b, Actual = %b",
                         case_id, expected, result_code);
                fail_count = fail_count + 1;
            end

            if (framing_error || packet_error) begin
                $display("CASE %0d: FAIL | Communication error", case_id);
                fail_count = fail_count + 1;
            end
        end
    endtask

    initial begin
        pass_count = 0;
        fail_count = 0;

        rst_n = 0;
        uart_rx = 1;

        $dumpfile("sim/yosiml_classification.vcd");
        $dumpvars(0, yosiml_classification_tb);

        repeat(5) @(negedge clk);
        rst_n = 1;

        $display("\n==================================");
        $display(" YosiML CLASSIFICATION TEST");
        $display("==================================");

        // COLD
        run_case(1, 2, 5, 8, 9, 10, 3'b000);

        // HOT
        run_case(2, 45, 50, 55, 60, 70, 3'b010);

        // VERY HOT
        run_case(3, 100, 110, 120, 130, 140, 3'b011);

        // ABNORMAL
        run_case(4, 20, 25, -5, 30, 35, 3'b100);

        // SENSOR FAULT
        run_case(5, 0, 0, 0, 0, 0, 3'b101);

        $display("\n==================================");
        $display(" CLASSIFICATION TEST SUMMARY");
        $display("==================================");
        $display("Passed: %0d", pass_count);
        $display("Failed: %0d", fail_count);

        if (fail_count == 0)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");

        $display("==================================");

        $finish;
    end

    // Timeout protection
    initial begin
        #100000000;
        $display("ERROR: Simulation timeout");
        $finish;
    end

endmodule

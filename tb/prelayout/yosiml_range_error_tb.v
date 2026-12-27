`timescale 1ns/1ps

module yosiml_range_error_tb;

    reg clk;
    reg rst_n;
    reg uart_rx;

    wire [2:0] result_code;
    wire result_valid;
    wire framing_error;
    wire packet_error;

    integer pass_count;
    integer fail_count;
    integer packet_error_count;

    localparam BIT_PERIOD_NS = 800;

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
    // PACKET ERROR MONITOR
    // --------------------------------

    always @(posedge clk) begin
        if (packet_error)
            packet_error_count = packet_error_count + 1;
    end

    // --------------------------------
    // UART BYTE TRANSMISSION
    // --------------------------------

    task send_uart_byte;
        input [7:0] data;
        integer i;

        begin
            // Start bit
            uart_rx = 0;
            #(BIT_PERIOD_NS);

            // Data bits (LSB first)
            for (i = 0; i < 8; i = i + 1) begin
                uart_rx = data[i];
                #(BIT_PERIOD_NS);
            end

            // Stop bit
            uart_rx = 1;
            #(BIT_PERIOD_NS);
        end
    endtask

    // --------------------------------
    // SEND PACKET WITH AUTOMATIC CHECKSUM
    // --------------------------------

    task send_packet;
        input [7:0] msb;
        input [7:0] lsb;

        reg [7:0] checksum;

        begin
            checksum = 8'hA5 ^ msb ^ lsb;

            send_uart_byte(8'hA5);
            send_uart_byte(msb);
            send_uart_byte(lsb);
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
    // MAIN TEST
    // --------------------------------

    initial begin

        pass_count = 0;
        fail_count = 0;
        packet_error_count = 0;

        rst_n = 0;
        uart_rx = 1;

        $dumpfile("sim/yosiml_range_error.vcd");
        $dumpvars(0, yosiml_range_error_tb);

        repeat(5) @(negedge clk);
        rst_n = 1;

        // TEST 1: Send +300 degrees C
        // 300 decimal = 16'h012C
        // Checksum = A5 XOR 01 XOR 2C = 88

        send_packet(8'h01, 8'h2C);

        repeat(5) @(posedge clk);
        #1;

        if (packet_error_count == 1) begin
            $display("PASS: +300 temperature rejected");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: +300 temperature not rejected");
            fail_count = fail_count + 1;
        end

        // TEST 2: Verify invalid value was not accepted

        if (DUT.temperature_valid == 0) begin
            $display("PASS: Out-of-range value not accepted");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: Out-of-range value accepted");
            fail_count = fail_count + 1;
        end

        // TEST 3: Send five valid temperatures

        send_packet(8'h00, 8'h0F);
        wait_sample_interval();

        send_packet(8'h00, 8'h14);
        wait_sample_interval();

        send_packet(8'h00, 8'h19);
        wait_sample_interval();

        send_packet(8'h00, 8'h1E);
        wait_sample_interval();

        send_packet(8'h00, 8'h23);

        // Wait for classification

        wait(result_valid === 1'b1);
        #1;

        if (DUT.T1 == 15 &&
            DUT.T2 == 20 &&
            DUT.T3 == 25 &&
            DUT.T4 == 30 &&
            DUT.T5 == 35) begin

            $display("PASS: Only valid temperatures sampled");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: Sample values incorrect");
            fail_count = fail_count + 1;
        end

        // TEST 4: Verify final classification

        if (result_code == 3'b001) begin
            $display("PASS: Correct NORMAL classification");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: Incorrect classification");
            fail_count = fail_count + 1;
        end

        // --------------------------------
        // TEST SUMMARY
        // --------------------------------

        $display("\n================================");
        $display(" YosiML RANGE ERROR TEST");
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

    // --------------------------------
    // TIMEOUT PROTECTION
    // --------------------------------

    initial begin
        #100000000;
        $display("ERROR: Simulation timeout");
        $finish;
    end

endmodule

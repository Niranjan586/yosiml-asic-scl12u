`timescale 1ns/1ps

module yosiml_checksum_error_tb;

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

    // Monitor packet errors
    always @(posedge clk) begin
        if (packet_error)
            packet_error_count = packet_error_count + 1;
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

    // Send packet with specified checksum
    task send_packet;
        input [7:0] msb;
        input [7:0] lsb;
        input [7:0] checksum;
        begin
            send_uart_byte(8'hA5);
            send_uart_byte(msb);
            send_uart_byte(lsb);
            send_uart_byte(checksum);
        end
    endtask

    // Send a valid temperature packet
    task send_valid_temperature;
        input integer value;
        reg [15:0] word;
        reg [7:0] checksum;
        begin
            word = value;
            checksum = 8'hA5 ^ word[15:8] ^ word[7:0];

            send_packet(
                word[15:8],
                word[7:0],
                checksum
            );
        end
    endtask

    task wait_sample_interval;
        begin
            repeat(400) @(posedge clk);
            #1;
        end
    endtask

    initial begin
        pass_count = 0;
        fail_count = 0;
        packet_error_count = 0;

        rst_n = 0;
        uart_rx = 1;

        $dumpfile("sim/yosiml_checksum_error.vcd");
        $dumpvars(0, yosiml_checksum_error_tb);

        repeat(5) @(negedge clk);
        rst_n = 1;

        // Send incorrect packet:
        // 25 degrees C should have checksum BC.
        // We deliberately send 00.

        send_packet(8'h00, 8'h19, 8'h00);

        repeat(5) @(posedge clk);
        #1;

        if (packet_error_count == 1) begin
            $display("PASS: Incorrect checksum detected");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: Incorrect checksum not detected");
            fail_count = fail_count + 1;
        end

        if (DUT.temperature_valid == 0) begin
            $display("PASS: Invalid packet was rejected");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: Invalid packet was accepted");
            fail_count = fail_count + 1;
        end

        // Now send five valid temperatures.
        // The invalid packet must not become T1.

        send_valid_temperature(15);
        wait_sample_interval();

        send_valid_temperature(20);
        wait_sample_interval();

        send_valid_temperature(25);
        wait_sample_interval();

        send_valid_temperature(30);
        wait_sample_interval();

        send_valid_temperature(35);

        wait(result_valid === 1'b1);
        #1;

        if (DUT.T1 == 15 &&
            DUT.T2 == 20 &&
            DUT.T3 == 25 &&
            DUT.T4 == 30 &&
            DUT.T5 == 35) begin

            $display("PASS: Only valid packets were sampled");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: Sample values incorrect");
            fail_count = fail_count + 1;
        end

        if (result_code == 3'b001) begin
            $display("PASS: Correct NORMAL classification");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: Incorrect classification");
            fail_count = fail_count + 1;
        end

        $display("\n================================");
        $display(" CHECKSUM ERROR TEST SUMMARY");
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

    // Timeout protection
    initial begin
        #100000000;
        $display("ERROR: Simulation timeout");
        $finish;
    end

endmodule

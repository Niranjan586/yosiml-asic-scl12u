`timescale 1ns/1ps

module uart_rx_tb;

    parameter CLKS_PER_BIT = 1042;

    reg clk;
    reg rst_n;
    reg rx;

    wire [7:0] rx_data;
    wire rx_valid;
    wire framing_error;

    integer valid_count;
    integer error_count;
    integer i;

    // Instantiate UART receiver
    uart_rx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) uut (
        .clk(clk),
        .rst_n(rst_n),
        .rx(rx),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .framing_error(framing_error)
    );

    // 10 MHz clock: 100 ns period
    initial begin
        clk = 1'b0;
        forever #50 clk = ~clk;
    end

    // Monitor receiver outputs
    always @(posedge clk) begin
        if (rx_valid) begin
            valid_count = valid_count + 1;
            $display("[%0t] RX VALID: Data = 0x%02h",
                     $time, rx_data);
        end

        if (framing_error) begin
            error_count = error_count + 1;
            $display("[%0t] FRAMING ERROR DETECTED",
                     $time);
        end
    end

    // Task to transmit one UART byte
    task uart_send_byte;
        input [7:0] data;
        input stop_bit;

        integer j;

        begin
            // Start bit
            @(negedge clk);
            rx = 1'b0;

            repeat (CLKS_PER_BIT)
                @(negedge clk);

            // Eight data bits, LSB first
            for (j = 0; j < 8; j = j + 1) begin
                rx = data[j];

                repeat (CLKS_PER_BIT)
                    @(negedge clk);
            end

            // Stop bit
            rx = stop_bit;

            repeat (CLKS_PER_BIT)
                @(negedge clk);

            // Return to idle
            rx = 1'b1;
        end
    endtask

    // Main test sequence
    initial begin

        $dumpfile("uart_rx.vcd");
        $dumpvars(0, uart_rx_tb);

        valid_count = 0;
        error_count = 0;

        rst_n = 1'b0;
        rx = 1'b1;

        $display("--------------------------------");
        $display(" YosiML UART RX TESTBENCH");
        $display("--------------------------------");

        // Reset
        repeat (10) @(negedge clk);
        rst_n = 1'b1;

        repeat (10) @(negedge clk);

        // TEST 1: Receive 0xA5
        $display("\nTEST 1: Sending 0xA5");

        uart_send_byte(8'hA5, 1'b1);

        repeat (10) @(posedge clk);

        if (valid_count == 1 && rx_data == 8'hA5)
            $display("TEST 1 PASSED");
        else
            $display("TEST 1 FAILED");

        // TEST 2: Receive 0x55
        $display("\nTEST 2: Sending 0x55");

        uart_send_byte(8'h55, 1'b1);

        repeat (10) @(posedge clk);

        if (valid_count == 2 && rx_data == 8'h55)
            $display("TEST 2 PASSED");
        else
            $display("TEST 2 FAILED");

        // TEST 3: Receive 0x00
        $display("\nTEST 3: Sending 0x00");

        uart_send_byte(8'h00, 1'b1);

        repeat (10) @(posedge clk);

        if (valid_count == 3 && rx_data == 8'h00)
            $display("TEST 3 PASSED");
        else
            $display("TEST 3 FAILED");

        // TEST 4: Invalid stop bit
        $display("\nTEST 4: Sending invalid stop bit");

        uart_send_byte(8'hA5, 1'b0);

        repeat (10) @(posedge clk);

        if (error_count == 1)
            $display("TEST 4 PASSED");
        else
            $display("TEST 4 FAILED");

        // Final result
        $display("\n--------------------------------");
        $display(" UART RX TEST SUMMARY");
        $display("--------------------------------");

        $display("Valid bytes received : %0d", valid_count);
        $display("Framing errors       : %0d", error_count);

        if (valid_count == 3 && error_count == 1)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");

        $display("--------------------------------");

        #1000;
        $finish;

    end

endmodule

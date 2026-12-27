`timescale 1ns/1ps

module display_formatter_tb;

    reg clk;
    reg rst_n;
    reg batch_valid;

    reg signed [8:0] T1, T2, T3, T4, T5;
    reg signed [8:0] min_temp, max_temp;

    reg [2:0] result_code;

    wire tx;
    wire busy;
    wire packet_done;

    localparam CLKS_PER_BIT = 4;
    localparam BIT_PERIOD = 40;

    reg [7:0] expected [0:16];
    reg [7:0] received;

    integer i;
    integer pass_count;
    integer fail_count;

    display_formatter #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) DUT (
        .clk(clk),
        .rst_n(rst_n),
        .batch_valid(batch_valid),

        .T1(T1),
        .T2(T2),
        .T3(T3),
        .T4(T4),
        .T5(T5),

        .min_temp(min_temp),
        .max_temp(max_temp),

        .result_code(result_code),

        .tx(tx),
        .busy(busy),
        .packet_done(packet_done)
    );

    // 10 MHz clock
    always #5 clk = ~clk;

    // Receive one UART byte
    task receive_uart_byte;
        output reg [7:0] data;
        integer bit_number;

        begin
            @(negedge tx);

            // Wait for the center of data bit 0
            #(BIT_PERIOD + BIT_PERIOD/2);

            for (bit_number = 0;
                 bit_number < 8;
                 bit_number = bit_number + 1) begin

                data[bit_number] = tx;
                #BIT_PERIOD;

            end

            // Check stop bit
            if (tx !== 1'b1) begin
                $display("FAIL: UART stop bit incorrect");
                fail_count = fail_count + 1;
            end
        end
    endtask

    initial begin

        clk = 0;
        rst_n = 0;
        batch_valid = 0;

        T1 = 0;
        T2 = 0;
        T3 = 0;
        T4 = 0;
        T5 = 0;

        min_temp = 0;
        max_temp = 0;
        result_code = 0;

        pass_count = 0;
        fail_count = 0;

        // Expected packet:
        // Header + 5 temperatures + min + max
        // + classification + checksum

        expected[0]  = 8'h5A;

        expected[1]  = 8'h00;
        expected[2]  = 8'h08;

        expected[3]  = 8'h00;
        expected[4]  = 8'h0C;

        expected[5]  = 8'h00;
        expected[6]  = 8'h19;

        expected[7]  = 8'h00;
        expected[8]  = 8'h23;

        expected[9]  = 8'h00;
        expected[10] = 8'h2A;

        expected[11] = 8'h00;
        expected[12] = 8'h08;

        expected[13] = 8'h00;
        expected[14] = 8'h2A;

        expected[15] = 8'h02;

        expected[16] = 8'h6E;

        // Reset
        repeat (5) @(negedge clk);
        rst_n = 1;

        // Apply sample batch
        T1 = 9'sd8;
        T2 = 9'sd12;
        T3 = 9'sd25;
        T4 = 9'sd35;
        T5 = 9'sd42;

        min_temp = 9'sd8;
        max_temp = 9'sd42;

        result_code = 3'b010; // HOT

        // Start transmission
        @(negedge clk);
        batch_valid = 1;

        @(negedge clk);
        batch_valid = 0;

        $display("\n================================");
        $display(" YosiML DISPLAY PACKET TEST");
        $display("================================");

        // Receive and verify all 17 bytes
        for (i = 0; i < 17; i = i + 1) begin

            receive_uart_byte(received);

            if (received === expected[i]) begin

                $display(
                    "PASS: Byte %0d | Expected=%02h Received=%02h",
                    i, expected[i], received
                );

                pass_count = pass_count + 1;

            end

            else begin

                $display(
                    "FAIL: Byte %0d | Expected=%02h Received=%02h",
                    i, expected[i], received
                );

                fail_count = fail_count + 1;

            end

        end

        // Wait for packet completion
        wait(packet_done == 1'b1);

        $display("\n================================");
        $display(" DISPLAY PACKET TEST SUMMARY");
        $display("================================");

        $display("Total bytes : 17");
        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        if (pass_count == 17 && fail_count == 0)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");

        $display("================================");

        $finish;

    end

    // Simulation timeout
    initial begin
        #100000;
        $display("ERROR: Simulation timeout");
        $finish;
    end

endmodule

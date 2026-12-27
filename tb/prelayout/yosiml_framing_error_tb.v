`timescale 1ns/1ps

module yosiml_framing_error_tb;

    reg clk;
    reg rst_n;
    reg uart_rx;

    wire [2:0] result_code;
    wire result_valid;
    wire framing_error;
    wire packet_error;

    integer pass_count;
    integer fail_count;
    integer framing_error_count;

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
    // FRAMING ERROR MONITOR
    // --------------------------------

    always @(posedge clk) begin
        if (framing_error)
            framing_error_count = framing_error_count + 1;
    end

    // --------------------------------
    // SEND UART BYTE WITH VALID STOP BIT
    // --------------------------------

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

    // --------------------------------
    // SEND UART BYTE WITH INVALID STOP
    // --------------------------------

    task send_invalid_uart_byte;
        input [7:0] data;
        integer i;

        begin
            // Start bit
            uart_rx = 0;
            #(BIT_PERIOD_NS);

            // Eight data bits
            for (i = 0; i < 8; i = i + 1) begin
                uart_rx = data[i];
                #(BIT_PERIOD_NS);
            end

            // Incorrect stop bit
            uart_rx = 0;
            #(BIT_PERIOD_NS);

            // Return line to idle HIGH
            uart_rx = 1;
            #(BIT_PERIOD_NS * 2);
        end
    endtask

    // --------------------------------
    // SEND VALID TEMPERATURE PACKET
    // --------------------------------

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

    // --------------------------------
    // WAIT FOR SAMPLE INTERVAL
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
        framing_error_count = 0;

        rst_n = 0;
        uart_rx = 1;

        $dumpfile("sim/yosiml_framing_error.vcd");
        $dumpvars(0, yosiml_framing_error_tb);

        repeat(5) @(negedge clk);
        rst_n = 1;

        // TEST 1: Send a byte with invalid stop bit

        send_invalid_uart_byte(8'h55);

        repeat(5) @(posedge clk);
        #1;

        if (framing_error_count == 1) begin
            $display("PASS: UART framing error detected");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: UART framing error not detected");
            fail_count = fail_count + 1;
        end

        // TEST 2: Invalid byte must not be accepted

        if (DUT.rx_valid == 0) begin
            $display("PASS: Invalid UART byte not accepted");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: Invalid UART byte accepted");
            fail_count = fail_count + 1;
        end

        // TEST 3: Send five valid temperatures

        send_temperature(15);
        wait_sample_interval();

        send_temperature(20);
        wait_sample_interval();

        send_temperature(25);
        wait_sample_interval();

        send_temperature(30);
        wait_sample_interval();

        send_temperature(35);

        wait(result_valid === 1'b1);
        #1;

        if (DUT.T1 == 15 &&
            DUT.T2 == 20 &&
            DUT.T3 == 25 &&
            DUT.T4 == 30 &&
            DUT.T5 == 35) begin

            $display("PASS: Valid temperatures received correctly");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: Temperature samples incorrect");
            fail_count = fail_count + 1;
        end

        // TEST 4: Check final classification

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
        $display(" UART FRAMING ERROR TEST");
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

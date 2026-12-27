`timescale 1ns/1ps

module yosiml_rx_parser_tb;

    reg clk;
    reg rst_n;
    reg uart_rx_in;

    wire [7:0] rx_data;
    wire rx_valid;
    wire framing_error;

    wire signed [8:0] temperature;
    wire temperature_valid;
    wire packet_error;

    parameter CLKS_PER_BIT = 1042;

    integer pass_count;
    integer fail_count;
    integer event_count;
    integer framing_count;

    integer previous_count;
    integer i;

    reg signed [8:0] last_temperature;
    reg [1:0] last_event_type;

    // Event types:
    // 00 = No event
    // 01 = Valid temperature
    // 10 = Packet error

    // =====================================
    // UART RECEIVER
    // =====================================

    uart_rx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) uart_receiver (
        .clk(clk),
        .rst_n(rst_n),
        .rx(uart_rx_in),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .framing_error(framing_error)
    );

    // =====================================
    // PACKET PARSER
    // =====================================

    packet_parser parser (
        .clk(clk),
        .rst_n(rst_n),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .temperature(temperature),
        .temperature_valid(temperature_valid),
        .packet_error(packet_error)
    );

    // =====================================
    // CLOCK GENERATION: 10 MHz
    // =====================================

    initial begin
        clk = 1'b0;
        forever #50 clk = ~clk;
    end

    // =====================================
    // EVENT MONITOR
    // Records one-cycle output pulses
    // =====================================

    always @(posedge clk) begin
        #1;

        if (temperature_valid) begin
            last_temperature = temperature;
            last_event_type = 2'b01;
            event_count = event_count + 1;
        end

        if (packet_error) begin
            last_event_type = 2'b10;
            event_count = event_count + 1;
        end

        if (framing_error) begin
            framing_count = framing_count + 1;
        end
    end

    // =====================================
    // UART BIT TRANSMISSION
    // =====================================

    task send_uart_bit;
        input bit_value;

        begin
            @(negedge clk);
            uart_rx_in = bit_value;

            repeat (CLKS_PER_BIT)
                @(posedge clk);
        end
    endtask

    // =====================================
    // UART BYTE TRANSMISSION
    // 9600 baud, 8N1, LSB first
    // =====================================

    task send_uart_byte;
        input [7:0] data;

        integer bit_index;

        begin
            // Start bit
            send_uart_bit(1'b0);

            // Data bits
            for (bit_index = 0;
                 bit_index < 8;
                 bit_index = bit_index + 1) begin

                send_uart_bit(data[bit_index]);

            end

            // Stop bit
            send_uart_bit(1'b1);
        end
    endtask

    // =====================================
    // COMPLETE TEMPERATURE PACKET
    // =====================================

    task send_packet;
        input [15:0] temp;
        input [7:0] checksum;

        begin
            send_uart_byte(8'hA5);
            send_uart_byte(temp[15:8]);
            send_uart_byte(temp[7:0]);
            send_uart_byte(checksum);
        end
    endtask

    // =====================================
    // CHECK VALID TEMPERATURE
    // =====================================

    task test_valid_packet;
        input [15:0] temp;
        input [7:0] checksum;
        input signed [8:0] expected;
        input [8*64-1:0] test_name;

        begin
            // Capture event count BEFORE transmission
            previous_count = event_count;

            // Transmit packet
            send_packet(temp, checksum);

            // Allow output monitor to record the event
            repeat (5) @(posedge clk);
            #2;

            if (event_count == previous_count) begin

                $display("FAIL: %0s | No parser event detected",
                         test_name);

                fail_count = fail_count + 1;

            end
            else if (last_event_type == 2'b01 &&
                     last_temperature === expected) begin

                $display("PASS: %0s | Temperature = %0d",
                         test_name, last_temperature);

                pass_count = pass_count + 1;

            end
            else begin

                $display("FAIL: %0s | Expected = %0d, Received = %0d",
                         test_name, expected, last_temperature);

                fail_count = fail_count + 1;

            end
        end
    endtask

    // =====================================
    // CHECK REJECTED PACKET
    // =====================================

    task test_rejected_packet;
        input [15:0] temp;
        input [7:0] checksum;
        input [8*64-1:0] test_name;

        begin
            // Capture event count BEFORE transmission
            previous_count = event_count;

            // Transmit packet
            send_packet(temp, checksum);

            // Allow output monitor to record the event
            repeat (5) @(posedge clk);
            #2;

            if (event_count == previous_count) begin

                $display("FAIL: %0s | No parser event detected",
                         test_name);

                fail_count = fail_count + 1;

            end
            else if (last_event_type == 2'b10) begin

                $display("PASS: %0s | Packet rejected",
                         test_name);

                pass_count = pass_count + 1;

            end
            else begin

                $display("FAIL: %0s | Packet was accepted unexpectedly",
                         test_name);

                fail_count = fail_count + 1;

            end
        end
    endtask

    // =====================================
    // MAIN TEST SEQUENCE
    // =====================================

    initial begin

        rst_n = 1'b0;
        uart_rx_in = 1'b1;

        pass_count = 0;
        fail_count = 0;
        event_count = 0;
        framing_count = 0;

        last_temperature = 0;
        last_event_type = 2'b00;
        previous_count = 0;

        $dumpfile("yosiml_rx_parser.vcd");
        $dumpvars(0, yosiml_rx_parser_tb);

        // Reset
        repeat (10) @(negedge clk);

        rst_n = 1'b1;

        // UART idle period
        repeat (2 * CLKS_PER_BIT)
            @(posedge clk);

        // =================================
        // TEST 1: +25 Celsius
        // =================================

        $display("\nTEST 1: Positive temperature +25");

        test_valid_packet(
            16'h0019,
            8'hBC,
            9'sd25,
            "UART + Parser: +25 Celsius"
        );

        // =================================
        // TEST 2: +100 Celsius
        // =================================

        $display("\nTEST 2: Positive temperature +100");

        test_valid_packet(
            16'h0064,
            8'hC1,
            9'sd100,
            "UART + Parser: +100 Celsius"
        );

        // =================================
        // TEST 3: -10 Celsius
        // =================================

        $display("\nTEST 3: Negative temperature -10");

        test_valid_packet(
            16'hFFF6,
            8'hAC,
            -9'sd10,
            "UART + Parser: -10 Celsius"
        );

        // =================================
        // TEST 4: INCORRECT CHECKSUM
        // =================================

        $display("\nTEST 4: Incorrect checksum");

        test_rejected_packet(
            16'h0019,
            8'h00,
            "UART + Parser: Incorrect checksum"
        );

        // =================================
        // TEST 5: OUT OF RANGE +300
        // =================================

        $display("\nTEST 5: Out-of-range +300");

        test_rejected_packet(
            16'h012C,
            8'h88,
            "UART + Parser: Out-of-range +300"
        );

        // =================================
        // FINAL SUMMARY
        // =================================

        $display("\n================================");
        $display(" UART RX + PARSER TEST SUMMARY");
        $display("================================");

        $display("Total tests    : 5");
        $display("Passed         : %0d", pass_count);
        $display("Failed         : %0d", fail_count);
        $display("Framing errors : %0d", framing_count);

        $display("================================");

        if (fail_count == 0 && framing_count == 0)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");

        $display("================================\n");

        $finish;
    end

endmodule

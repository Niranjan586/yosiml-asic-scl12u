`timescale 1ns/1ps

module packet_parser_tb;

    reg clk;
    reg rst_n;
    reg [7:0] rx_data;
    reg rx_valid;

    wire signed [8:0] temperature;
    wire temperature_valid;
    wire packet_error;

    integer pass_count;
    integer fail_count;

    // Device Under Test
    packet_parser uut (
        .clk(clk),
        .rst_n(rst_n),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .temperature(temperature),
        .temperature_valid(temperature_valid),
        .packet_error(packet_error)
    );

    // 10 MHz clock
    initial begin
        clk = 1'b0;
        forever #50 clk = ~clk;
    end

    // Send one byte
    task send_byte;
        input [7:0] data;
        begin
            @(negedge clk);
            rx_data = data;
            rx_valid = 1'b1;

            @(negedge clk);
            rx_valid = 1'b0;
        end
    endtask

    // Send complete temperature packet
    task send_packet;
        input [15:0] temp;
        input [7:0] checksum;
        begin
            send_byte(8'hA5);
            send_byte(temp[15:8]);
            send_byte(temp[7:0]);
            send_byte(checksum);
        end
    endtask

    // Check accepted temperature
    task check_temperature;
        input signed [8:0] expected;
        input [127:0] test_name;
        begin
            // Check immediately after checksum processing
            #1;

            if (temperature_valid &&
                temperature === expected) begin

                $display("PASS: %0s | Temperature = %0d",
                         test_name, temperature);

                pass_count = pass_count + 1;
            end
            else begin

                $display("FAIL: %0s | Expected = %0d, Got = %0d | Valid = %b",
                         test_name, expected, temperature,
                         temperature_valid);

                fail_count = fail_count + 1;
            end
        end
    endtask

    // Check rejected packet
    task check_rejection;
        input [127:0] test_name;
        begin
            // Check immediately after checksum processing
            #1;

            if (packet_error) begin

                $display("PASS: %0s | Packet rejected",
                         test_name);

                pass_count = pass_count + 1;
            end
            else begin

                $display("FAIL: %0s | Packet was not rejected | Error = %b",
                         test_name, packet_error);

                fail_count = fail_count + 1;
            end
        end
    endtask

    // Main test sequence
    initial begin

        rst_n = 1'b0;
        rx_data = 8'd0;
        rx_valid = 1'b0;

        pass_count = 0;
        fail_count = 0;

        $dumpfile("packet_parser.vcd");
        $dumpvars(0, packet_parser_tb);

        // Apply reset
        repeat (5) @(negedge clk);
        rst_n = 1'b1;

        // --------------------------------
        // TEST 1: +25 degrees Celsius
        // --------------------------------

        send_packet(16'h0019, 8'hBC);
        check_temperature(9'sd25, "Positive temperature +25");

        // --------------------------------
        // TEST 2: +100 degrees Celsius
        // --------------------------------

        send_packet(16'h0064, 8'hC1);
        check_temperature(9'sd100, "Positive temperature +100");

        // --------------------------------
        // TEST 3: -10 degrees Celsius
        // --------------------------------

        send_packet(16'hFFF6, 8'hAC);
        check_temperature(-9'sd10, "Negative temperature -10");

        // --------------------------------
        // TEST 4: Incorrect checksum
        // --------------------------------

        send_packet(16'h0019, 8'h00);
        check_rejection("Incorrect checksum");

        // --------------------------------
        // TEST 5: Out-of-range +300
        // --------------------------------

        send_packet(16'h012C, 8'h88);
        check_rejection("Out-of-range temperature +300");

        // --------------------------------
        // FINAL TEST SUMMARY
        // --------------------------------

        $display("");
        $display("================================");
        $display("     PACKET PARSER TEST SUMMARY");
        $display("================================");

        $display("Total tests : 5");
        $display("Passed      : %0d", pass_count);
        $display("Failed      : %0d", fail_count);

        $display("================================");

        if (fail_count == 0)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");

        $display("");

        $finish;
    end

endmodule

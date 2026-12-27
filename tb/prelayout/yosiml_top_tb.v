`timescale 1ns/1ps

module yosiml_top_tb;

    reg clk;
    reg rst_n;
    reg uart_rx;

    wire [2:0] result_code;
    wire result_valid;
    wire framing_error;
    wire packet_error;

    integer pass_count;
    integer fail_count;
    integer i;

    localparam BIT_PERIOD_NS = 800;

    // Shortened sampling interval for simulation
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

    // Send one UART byte: 9600-baud-style 8N1 framing
    task send_uart_byte;
        input [7:0] data;
        integer bit_index;
        begin
            // Start bit
            uart_rx = 0;
            #(BIT_PERIOD_NS);

            // Eight data bits, LSB first
            for (bit_index = 0; bit_index < 8;
                 bit_index = bit_index + 1) begin
                uart_rx = data[bit_index];
                #(BIT_PERIOD_NS);
            end

            // Stop bit
            uart_rx = 1;
            #(BIT_PERIOD_NS);
        end
    endtask

    // Send one complete four-byte temperature packet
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

    // Wait for the shortened sampling interval
    task wait_sample_interval;
        begin
            repeat(400) @(posedge clk);
            #1;
        end
    endtask

    initial begin

        pass_count = 0;
        fail_count = 0;

        rst_n = 0;
        uart_rx = 1;

        $dumpfile("sim/yosiml_top.vcd");
        $dumpvars(0, yosiml_top_tb);

        repeat(5) @(negedge clk);
        rst_n = 1;

        // Sample 1: 15 degrees C
        send_packet(8'h00, 8'h0F);

        wait_sample_interval();

        // Sample 2: 20 degrees C
        send_packet(8'h00, 8'h14);

        wait_sample_interval();

        // Sample 3: 25 degrees C
        send_packet(8'h00, 8'h19);

        wait_sample_interval();

        // Sample 4: 30 degrees C
        send_packet(8'h00, 8'h1E);

        wait_sample_interval();

        // Sample 5: 35 degrees C
        send_packet(8'h00, 8'h23);

        // Wait for classifier output
        wait(result_valid === 1'b1);
        #1;

        $display("\n================================");
        $display(" YosiML TOP MODULE TEST");
        $display("================================");

        $display("T1 = %0d", $signed(DUT.T1));
        $display("T2 = %0d", $signed(DUT.T2));
        $display("T3 = %0d", $signed(DUT.T3));
        $display("T4 = %0d", $signed(DUT.T4));
        $display("T5 = %0d", $signed(DUT.T5));

        $display("Result code = %b", result_code);

        if (result_code == 3'b001) begin
            $display("PASS: Correct NORMAL classification");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: Expected NORMAL classification");
            fail_count = fail_count + 1;
        end

        if (framing_error == 0 && packet_error == 0) begin
            $display("PASS: No UART framing or packet errors");
            pass_count = pass_count + 1;
        end
        else begin
            $display("FAIL: UART or packet error detected");
            fail_count = fail_count + 1;
        end

        $display("\nPassed: %0d", pass_count);
        $display("Failed: %0d", fail_count);

        if (fail_count == 0)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");

        $display("================================");

        $finish;
    end

    // Simulation timeout protection
    initial begin
        #100000000;
        $display("ERROR: Simulation timeout");
        $finish;
    end

endmodule

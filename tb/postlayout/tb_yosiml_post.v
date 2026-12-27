`timescale 1ns/1ps

module tb_yosiml_post;

    reg clk;
    reg rst_n;
    reg uart_rx;

    wire [2:0] result_code;
    wire result_valid;
    wire framing_error;
    wire packet_error;
    wire uart_tx;

    localparam CLK_PERIOD_NS = 100; // 10 MHz
    localparam CLKS_PER_BIT = 1042;
    localparam BIT_PERIOD_NS = CLK_PERIOD_NS * CLKS_PER_BIT;

    integer pass_count;
    integer fail_count;
    reg saw_framing_err;
    reg saw_packet_err;

    yosiml_top dut (
        .clk(clk),
        .rst_n(rst_n),
        .uart_rx(uart_rx),
        .result_code(result_code),
        .result_valid(result_valid),
        .framing_error(framing_error),
        .packet_error(packet_error),
        .uart_tx(uart_tx)
    );

    initial begin
        $sdf_annotate("../runs/RUN/results/sta/yosiml_rt.sdf", dut);
    end

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD_NS/2) clk = ~clk;
    end

    always @(posedge clk) begin
        if (framing_error === 1'b1) saw_framing_err <= 1'b1;
        if (packet_error  === 1'b1) saw_packet_err  <= 1'b1;
    end

    task send_uart_byte;
        input [7:0] data;
        input stop_bit;
        integer i;
        begin
            uart_rx = 1'b0;
            #(BIT_PERIOD_NS);
            for (i = 0; i < 8; i = i + 1) begin
                uart_rx = data[i];
                #(BIT_PERIOD_NS);
            end
            uart_rx = stop_bit;
            #(BIT_PERIOD_NS);
            uart_rx = 1'b1;
        end
    endtask

    task send_packet;
        input [7:0] msb;
        input [7:0] lsb;
        input [7:0] checksum;
        begin
            send_uart_byte(8'hA5, 1'b1);
            send_uart_byte(msb,   1'b1);
            send_uart_byte(lsb,   1'b1);
            send_uart_byte(checksum, 1'b1);
        end
    endtask

    initial begin
        $dumpfile("tb_yosiml_post.vcd");
        $dumpvars(0, tb_yosiml_post);

        pass_count = 0;
        fail_count = 0;
        saw_framing_err = 1'b0;
        saw_packet_err  = 1'b0;

        rst_n   = 1'b0;
        uart_rx = 1'b1;
        repeat (10) @(negedge clk);

        if (result_valid === 1'b0 && framing_error === 1'b0 && packet_error === 1'b0 && uart_tx === 1'b1) begin
            $display("PASS: Post-layout reset outputs verified");
            pass_count = pass_count + 1;
        end else begin
            $display("FAIL: Post-layout reset outputs unexpected rv=%b fe=%b pe=%b tx=%b",
                     result_valid, framing_error, packet_error, uart_tx);
            fail_count = fail_count + 1;
        end

        rst_n = 1'b1;
        repeat (20) @(posedge clk);

        // 1. Framing error test (invalid stop bit = 0)
        saw_framing_err = 1'b0;
        send_uart_byte(8'h55, 1'b0);
        repeat (CLKS_PER_BIT * 2) @(posedge clk);
        if (saw_framing_err === 1'b1) begin
            $display("PASS: Post-layout framing_error asserted on bad stop bit");
            pass_count = pass_count + 1;
        end else begin
            $display("FAIL: Post-layout framing_error did not assert");
            fail_count = fail_count + 1;
        end

        // Wait idle
        #(BIT_PERIOD_NS * 2);

        // 2. Checksum error test
        saw_packet_err = 1'b0;
        send_packet(8'h00, 8'h19, 8'h00);
        repeat (50) @(posedge clk);
        if (saw_packet_err === 1'b1) begin
            $display("PASS: Post-layout packet_error asserted on bad checksum");
            pass_count = pass_count + 1;
        end else begin
            $display("FAIL: Post-layout packet_error did not assert on bad checksum");
            fail_count = fail_count + 1;
        end

        // 3. Out-of-range test (+300 = 0x012C)
        saw_packet_err = 1'b0;
        send_packet(8'h01, 8'h2C, (8'hA5 ^ 8'h01 ^ 8'h2C));
        repeat (50) @(posedge clk);
        if (saw_packet_err === 1'b1) begin
            $display("PASS: Post-layout packet_error asserted on +300 out-of-range");
            pass_count = pass_count + 1;
        end else begin
            $display("FAIL: Post-layout packet_error did not assert on out-of-range");
            fail_count = fail_count + 1;
        end

        // 4. Valid packet (+25 = 0x0019)
        saw_framing_err = 1'b0;
        saw_packet_err  = 1'b0;
        send_packet(8'h00, 8'h19, (8'hA5 ^ 8'h00 ^ 8'h19));
        repeat (50) @(posedge clk);
        if (saw_framing_err === 1'b0 && saw_packet_err === 1'b0) begin
            $display("PASS: Post-layout valid temperature packet accepted cleanly");
            pass_count = pass_count + 1;
        end else begin
            $display("FAIL: Unexpected error on valid packet fe=%b pe=%b", saw_framing_err, saw_packet_err);
            fail_count = fail_count + 1;
        end

        $display("========================================");
        $display("POST-LAYOUT SDF SIM: Passed=%0d Failed=%0d", pass_count, fail_count);
        if (fail_count == 0)
            $display("OVERALL RESULT: PASS");
        else
            $display("OVERALL RESULT: FAIL");
        $display("========================================");
        $finish;
    end

endmodule

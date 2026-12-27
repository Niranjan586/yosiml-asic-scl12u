
`timescale 1ns/1ps

module display_formatter #(
    parameter CLKS_PER_BIT = 1042
)(
    input wire clk,
    input wire rst_n,

    input wire batch_valid,

    input wire signed [8:0] T1,
    input wire signed [8:0] T2,
    input wire signed [8:0] T3,
    input wire signed [8:0] T4,
    input wire signed [8:0] T5,

    input wire signed [8:0] min_temp,
    input wire signed [8:0] max_temp,

    input wire [2:0] result_code,

    output wire tx,
    output reg busy,
    output reg packet_done
);

    localparam IDLE      = 2'd0;
    localparam SEND_BYTE = 2'd1;
    localparam WAIT_BYTE = 2'd2;

    reg [1:0] state;
    reg [4:0] byte_index;

    reg signed [8:0] t1_hold, t2_hold, t3_hold;
    reg signed [8:0] t4_hold, t5_hold;
    reg signed [8:0] min_hold, max_hold;

    reg [2:0] result_hold;
    reg [7:0] checksum_hold;

    reg [7:0] tx_data;
    reg tx_start;

    wire tx_busy;
    wire tx_done;


    // Sign-extend signed 9-bit temperature to 16 bits.
    function [15:0] extend_temp;
        input signed [8:0] value;
        begin
            extend_temp = {{7{value[8]}}, value};
        end
    endfunction


    // Sign-extended temperature values.
    wire [15:0] t1_ext, t2_ext, t3_ext;
    wire [15:0] t4_ext, t5_ext;
    wire [15:0] min_ext, max_ext;

    assign t1_ext  = extend_temp(t1_hold);
    assign t2_ext  = extend_temp(t2_hold);
    assign t3_ext  = extend_temp(t3_hold);
    assign t4_ext  = extend_temp(t4_hold);
    assign t5_ext  = extend_temp(t5_hold);

    assign min_ext = extend_temp(min_hold);
    assign max_ext = extend_temp(max_hold);


    // XOR checksum:
    // 0x5A header + five temperatures + min + max + classification.
    function [7:0] calculate_checksum;

        input signed [8:0] a, b, c, d, e;
        input signed [8:0] minimum, maximum;
        input [2:0] classification;

        begin

            calculate_checksum =
                8'h5A ^
                {8{a[8]}} ^ a[7:0] ^
                {8{b[8]}} ^ b[7:0] ^
                {8{c[8]}} ^ c[7:0] ^
                {8{d[8]}} ^ d[7:0] ^
                {8{e[8]}} ^ e[7:0] ^
                {8{minimum[8]}} ^ minimum[7:0] ^
                {8{maximum[8]}} ^ maximum[7:0] ^
                {5'b00000, classification};

        end

    endfunction


    // UART transmitter.
    uart_tx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) UART_TX_UNIT (

        .clk(clk),
        .rst_n(rst_n),

        .tx_start(tx_start),
        .tx_data(tx_data),

        .tx(tx),
        .tx_busy(tx_busy),
        .tx_done(tx_done)

    );


    // Select the byte to be transmitted.
    always @(*) begin

        case (byte_index)

            5'd0:  tx_data = 8'h5A;

            5'd1:  tx_data = t1_ext[15:8];
            5'd2:  tx_data = t1_ext[7:0];

            5'd3:  tx_data = t2_ext[15:8];
            5'd4:  tx_data = t2_ext[7:0];

            5'd5:  tx_data = t3_ext[15:8];
            5'd6:  tx_data = t3_ext[7:0];

            5'd7:  tx_data = t4_ext[15:8];
            5'd8:  tx_data = t4_ext[7:0];

            5'd9:  tx_data = t5_ext[15:8];
            5'd10: tx_data = t5_ext[7:0];

            5'd11: tx_data = min_ext[15:8];
            5'd12: tx_data = min_ext[7:0];

            5'd13: tx_data = max_ext[15:8];
            5'd14: tx_data = max_ext[7:0];

            5'd15: tx_data = {5'b00000, result_hold};
            5'd16: tx_data = checksum_hold;

            default: tx_data = 8'h00;

        endcase

    end


    // Packet transmission controller.
    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;
            byte_index <= 5'd0;

            t1_hold <= 9'sd0;
            t2_hold <= 9'sd0;
            t3_hold <= 9'sd0;
            t4_hold <= 9'sd0;
            t5_hold <= 9'sd0;

            min_hold <= 9'sd0;
            max_hold <= 9'sd0;

            result_hold <= 3'd0;
            checksum_hold <= 8'd0;

            tx_start <= 1'b0;
            busy <= 1'b0;
            packet_done <= 1'b0;

        end

        else begin

            // Default one-cycle control pulses.
            tx_start <= 1'b0;
            packet_done <= 1'b0;


            case (state)


                // --------------------------------------------
                // IDLE: Capture a completed temperature batch.
                // --------------------------------------------

                IDLE: begin

                    busy <= 1'b0;

                    if (batch_valid) begin

                        t1_hold <= T1;
                        t2_hold <= T2;
                        t3_hold <= T3;
                        t4_hold <= T4;
                        t5_hold <= T5;

                        min_hold <= min_temp;
                        max_hold <= max_temp;

                        result_hold <= result_code;

                        checksum_hold <= calculate_checksum(
                            T1, T2, T3, T4, T5,
                            min_temp, max_temp, result_code
                        );

                        byte_index <= 5'd0;

                        busy <= 1'b1;
                        state <= SEND_BYTE;

                    end

                end


                // --------------------------------------------
                // SEND_BYTE: Start transmission when UART is idle.
                // --------------------------------------------

                SEND_BYTE: begin

                    if (!tx_busy) begin

                        tx_start <= 1'b1;
                        state <= WAIT_BYTE;

                    end

                end


                // --------------------------------------------
                // WAIT_BYTE: Wait until the current byte finishes.
                // --------------------------------------------

                WAIT_BYTE: begin

                    if (tx_done) begin

                        if (byte_index == 5'd16) begin

                            state <= IDLE;
                            busy <= 1'b0;
                            packet_done <= 1'b1;

                        end

                        else begin

                            byte_index <= byte_index + 1'b1;
                            state <= SEND_BYTE;

                        end

                    end

                end


                // --------------------------------------------
                // Default recovery.
                // --------------------------------------------

                default: begin

                    state <= IDLE;
                    byte_index <= 5'd0;
                    tx_start <= 1'b0;
                    busy <= 1'b0;

                end

            endcase

        end

    end

endmodule


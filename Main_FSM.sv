module Main_FSM (
    input logic clk,
    input logic reset,
    input [3:0] KEY,
    input logic VGA_VS,
    input logic config_finished,
    input logic preprocess_done,
    output logic hold_preprocessed,
    output logic net_start,
    input logic net_done,
    output logic debug,
    output logic [3:0] state
);

    enum logic [3:0] {
        CONFIGURING,
        IDLE,
        CHECK_SECOND,
        WAIT_FRAME,
        INFERENCE,
        DONE,
        DEBUG
    } curr_state, next_state;
    logic [7:0] waited_frames;
    logic wait_counter_enable, wait_counter_reset;

    assign state = curr_state;

    Counter #(8) wait_counter_inst(
        .clk(VGA_VS),
        .reset(wait_counter_reset),
        .enable(wait_counter_enable),
        .count(waited_frames)
    );

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            curr_state <= CONFIGURING;
        end else begin
            curr_state <= next_state;
        end
    end

    always_comb begin
        next_state = curr_state;
        if (~KEY[2]) begin
            next_state = DEBUG; // Force debug state if KEY[2] is pressed
        end else begin
            unique case(curr_state)
                CONFIGURING: begin
                    if (config_finished) next_state = IDLE;
                end

                IDLE: begin
                    if (~KEY[3]) next_state = CHECK_SECOND;
                end

                CHECK_SECOND: begin
                    if (waited_frames >= 6) next_state = WAIT_FRAME;
                end

                WAIT_FRAME: begin
                    if (preprocess_done) next_state = WAIT_FRAME;;
                end

                INFERENCE: begin
                    if (net_done) next_state = DONE;
                end

                DONE: begin
                    next_state = CHECK_SECOND;
                end

                DEBUG: begin
                    if (~KEY[1]) next_state = IDLE;
                end

                default:;
            endcase
        end
    end

    always_comb begin
        net_start = 1'b0;
        hold_preprocessed = 1'b1; // active low
        wait_counter_enable = 1'b0;
        wait_counter_reset = 1'b1;
        debug = 1'b0;

        case (curr_state)
            CONFIGURING:;

            IDLE:;

            CHECK_SECOND: begin
                wait_counter_enable = 1'b1;
                wait_counter_reset = 1'b0;
            end

            WAIT_FRAME:;

            INFERENCE: begin
                hold_preprocessed = 1'b0; // active low
                net_start = 1'b1;
            end

            DONE:;

            DEBUG: begin
                debug = 1'b1;
                hold_preprocessed = 1'b1;
            end

            default:;

        endcase
    end


endmodule
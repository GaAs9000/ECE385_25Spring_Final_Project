module Preprocess_Controller(
    input logic clk25,
    input logic reset,
    input logic [7:0] read_data_gray,
    input logic invert,
    input logic [7:0] threshold,
    input logic detectArea,
    input logic hold,
    output logic signed [31:0] preprocessed_data,
    output logic [9:0] preprocessed_data_addr,
    output logic preprocessed_data_wren,
    output logic done,
    output logic [2:0] state
);

    logic [9:0] counter;
    logic counter_enable, counter_reset;
    logic signed [31:0] extended_data; // fixed point representation

    assign preprocessed_data = extended_data;
    assign preprocessed_data_addr = counter[9:0];

    assign state = curr_state;

    Counter #(10) counter_inst(
        .clk(clk25),
        .reset(counter_reset),
        .enable(counter_enable),
        .count(counter)
    );

    always_comb begin
        if (invert ^ (read_data_gray > threshold)) extended_data = 32'h01000000;
        else extended_data = 32'h00000000;
    end

    // FSM
    enum logic [2:0] {
        IDLE,
        LOAD,
        WAIT,
        DONE,
        POST_DONE
    } curr_state, next_state;

    always_ff @(posedge clk25 or posedge reset) begin
        if (reset) begin
            curr_state <= IDLE;
        end else begin
            curr_state <= next_state;
        end
    end

    always_comb begin
        next_state = curr_state;
        unique case (curr_state)
            IDLE: begin
                if (detectArea && !hold) begin
                    next_state = LOAD;
                end
            end

            LOAD: begin
                if (counter == 10'd1023) next_state = DONE;
                else if (~detectArea) next_state = WAIT;
            end

            WAIT: begin
                if (detectArea) next_state = LOAD;
            end

            DONE: begin
                next_state = POST_DONE;
            end

            POST_DONE: begin
                next_state = IDLE;
            end

            default:;
        endcase
    end

    always_comb begin
        preprocessed_data_wren = 1'b0;
        done = 1'b0;
        counter_enable = 1'b0;
        counter_reset = 1'b0;

        case (curr_state)
            IDLE: begin
                counter_reset = 1'b1; // Reset counter when entering IDLE
            end

            LOAD: begin
                preprocessed_data_wren = 1'b1;
                counter_enable = 1'b1;
            end

            DONE: begin
                done = 1'b1;
                counter_reset = 1'b1; // Reset counter for next operation
            end

            POST_DONE: begin
                done = 1'b1;
                counter_reset = 1'b1; // Reset counter for next operation
            end

            default:;
        endcase
    end

endmodule
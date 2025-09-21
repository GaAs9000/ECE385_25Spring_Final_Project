module ANN (
    input logic clk,
    input logic reset,
    input logic start,
    input logic [31:0] sample_data,
    output logic [9:0] sample_data_addr,
    output logic done,
    output logic [3:0] inference
);

    logic [9:0] x;
    logic [4:0] y;  // Changed to handle 32 hidden units (5 bits)

    assign sample_data_addr = x;

    logic signed [31:0] weight1, weight2;
    logic signed [31:0] bias1, bias2;
    logic signed [31:0] mult_result;
    logic signed [31:0] mult_a, mult_b;

    // Hidden layer storage (32 units)
    logic signed [31:0] hidden_outputs [0:31];
    logic signed [31:0] hidden_with_bias;
    
    logic signed [31:0] logits [0:9];
    logic signed [31:0] max_logit;
    logic [3:0] max_index;

    // Single multiplier with input multiplexing
    always_comb begin
        // Select inputs based on current layer
        if (curr_state == LAYER1_LOAD_ADDR || curr_state == LAYER1_COMPUTE) begin
            mult_a = sample_data;
            mult_b = weight1;
        end else if (curr_state == LAYER2_LOAD_ADDR || curr_state == LAYER2_COMPUTE) begin
            mult_a = hidden_outputs[x[4:0]];  // Changed to 5 bits for 32 units
            mult_b = weight2;
        end else begin
            mult_a = 32'h0;
            mult_b = 32'h0;
        end
    end

    // Instantiate single multiplier for fixed-point arithmetic
    Mult mult_inst (
        .a(mult_a),
        .b(mult_b),
        .c(mult_result)
    );

    // Layer 1: 1024 inputs -> 32 hidden units
    OCM_RO #(15, 32, "ANN/weights/weight1.txt") weight1_ocm (
        .rdaddress({y[4:0], x}),  // 5 bits for y (32 units), 10 bits for x (1024 features)
        .rdclock(clk),
        .q(weight1)
    );
    
    OCM_RO #(5, 32, "ANN/weights/bias1.txt") bias1_ocm (
        .rdaddress(y[4:0]),  // 5 bits for 32 units
        .rdclock(clk),
        .q(bias1)
    );

    // Layer 2: 32 hidden -> 10 outputs
    OCM_RO #(9, 32, "ANN/weights/weight2.txt") weight2_ocm (
        .rdaddress({y[3:0], x[4:0]}),  // 4 bits for output class, 5 bits for hidden unit
        .rdclock(clk),
        .q(weight2)
    );
    
    OCM_RO #(4, 32, "ANN/weights/bias2.txt") bias2_ocm (
        .rdaddress(y[3:0]),  // Pad to 8 bits with zeros
        .rdclock(clk),
        .q(bias2)
    );

    enum logic [3:0] {
        IDLE,
        LAYER1_LOAD_ADDR,
        LAYER1_COMPUTE,
        LAYER1_BIAS,
        LAYER2_LOAD_ADDR,
        LAYER2_COMPUTE,
        LAYER2_BIAS,
        FIND_MAX,
        DONE
    } curr_state, next_state;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            curr_state <= IDLE;
            x <= 0;
            y <= 0;
            inference <= 0;
        end else begin
            curr_state <= next_state;
            case (curr_state)
                IDLE: begin
                    x <= 0;
                    y <= 0;
                    // Clear hidden outputs and logits
                    for (int i = 0; i < 32; i++) begin  // Changed to 32
                        hidden_outputs[i] <= 0;
                    end
                    for (int i = 0; i < 10; i++) begin
                        logits[i] <= 0;
                    end
                end

                LAYER1_LOAD_ADDR: begin
                    // Just set address and wait for memory read
                end

                LAYER1_COMPUTE: begin
                    // Accumulate to hidden layer using weight from previous cycle
                    hidden_outputs[y] <= hidden_outputs[y] + mult_result;
                    if (x < 1023) begin
                        x <= x + 1;
                    end else begin
                        x <= 0;
                        // Don't increment y here, keep it for bias addition
                    end
                end

                LAYER1_BIAS: begin
                    // Add bias to current hidden unit and apply ReLU
                    // Using non-blocking assignment for all sequential logic
                    hidden_outputs[y] <= ((hidden_outputs[y] + bias1) > 0) ? 
                                        (hidden_outputs[y] + bias1) : 32'h0;
                    
                    // Move to next hidden unit AFTER applying bias+ReLU
                    if (y < 31) begin
                        y <= y + 1;
                    end else begin
                        // Reset for Layer 2
                        y <= 0;
                    end
                end

                LAYER2_LOAD_ADDR: begin
                    // Just set address and wait for memory read
                end

                LAYER2_COMPUTE: begin
                    // Accumulate to output layer using weight from previous cycle
                    logits[y] <= logits[y] + mult_result;
                    if (x < 31) begin
                        x <= x + 1;
                    end else begin
                        x <= 0;
                        // Don't increment y here, keep it for bias addition
                    end
                end

                LAYER2_BIAS: begin
                    // Add bias to current output unit
                    logits[y] <= logits[y] + bias2;
                    
                    // Move to next output unit AFTER applying bias
                    if (y < 9) begin
                        y <= y + 1;
                    end else begin
                        // All outputs processed
                        y <= 0;
                    end
                end

                DONE: begin
                    inference <= inference_tmp;
                    x <= 0;
                    y <= 0;
                end

                default:;
            endcase
        end
    end

    always_comb begin
        next_state = curr_state;
        unique case (curr_state)
            IDLE: begin
                if (start) begin
                    next_state = LAYER1_LOAD_ADDR;
                end
            end

            LAYER1_LOAD_ADDR: begin
                next_state = LAYER1_COMPUTE;
            end

            LAYER1_COMPUTE: begin
                if (x < 1023) begin
                    next_state = LAYER1_LOAD_ADDR;
                end else begin
                    // When we finish all features for a hidden unit, add bias
                    next_state = LAYER1_BIAS;
                end
            end

            LAYER1_BIAS: begin
                if (y >= 31) begin
                    // All hidden units processed, move to layer 2
                    next_state = LAYER2_LOAD_ADDR;
                end else begin
                    // Process next hidden unit
                    next_state = LAYER1_LOAD_ADDR;
                end
            end

            LAYER2_LOAD_ADDR: begin
                next_state = LAYER2_COMPUTE;
            end

            LAYER2_COMPUTE: begin
                if (x < 31) begin
                    next_state = LAYER2_LOAD_ADDR;
                end else begin
                    // When we finish all hidden units for an output, add bias
                    next_state = LAYER2_BIAS;
                end
            end

            LAYER2_BIAS: begin
                if (y >= 9) begin
                    // All outputs processed, find max
                    next_state = FIND_MAX;
                end else begin
                    // Process next output
                    next_state = LAYER2_LOAD_ADDR;
                end
            end

            FIND_MAX: begin
                next_state = DONE;
            end

            DONE: begin
                next_state = IDLE;
            end
        endcase
    end

    logic signed [3:0] inference_tmp;

    always_comb begin
        done = 1'b0;
        inference_tmp = 0;
        max_logit = 0;
        max_index = 0;
        case (curr_state)
            IDLE:;

            LAYER1_COMPUTE:;
            LAYER2_COMPUTE:;

            FIND_MAX: begin
                done = 1'b1;
                // find max
                max_logit = logits[0];
                max_index = 0;
                for (int i = 1; i < 10; i++) begin
                    if (logits[i] > max_logit) begin
                        max_logit = logits[i];
                        max_index = i;
                    end
                end
                inference_tmp = max_index;
            end

            DONE: begin
                done = 1'b1;
                // find max
                max_logit = logits[0];
                max_index = 0;
                for (int i = 1; i < 10; i++) begin
                    if (logits[i] > max_logit) begin
                        max_logit = logits[i];
                        max_index = i;
                    end
                end
                inference_tmp = max_index;
            end

            default:;
        endcase
    end

endmodule

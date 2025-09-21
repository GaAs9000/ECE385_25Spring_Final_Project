module Counter #(parameter WIDTH = 7) (
    input logic clk,
    input logic reset,
    input logic enable,
    output logic [WIDTH-1:0] count
);
    logic [WIDTH-1:0] counter;
    assign count = counter;
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            counter <= 0;
        end else if (enable) begin
            counter <= counter + 1;
        end
    end

endmodule
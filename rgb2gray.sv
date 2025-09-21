module Rgb2Gray(
    input logic [11:0] rgb,
    output logic [7:0] gray
);
    
    // Convert to 8-bit components for calculation
    logic [7:0] r8, g8, b8;
    assign r8 = {rgb[11:8], rgb[11:8]};
    assign g8 = {rgb[7:4], rgb[7:4]};
    assign b8 = {rgb[3:0], rgb[3:0]};
    
    // Weighted sum using fixed-point arithmetic
    // Coefficients: R=0.299≈77/256, G=0.587≈150/256, B=0.114≈29/256
    logic [15:0] gray_calc;
    assign gray_calc = (r8 * 77 + g8 * 150 + b8 * 29) >> 8;
    assign gray = gray_calc[7:0];

endmodule

module Address_Generator (
    input  logic        CLK25,      // 25 MHz clock
    input  logic        enable,     // enable signal  
    input  logic        vsync,
    output logic [16:0] address     // generated address
);

    logic [16:0] val = 17'b0;       // intermediate signal
    
    assign address = val;           // generated address
    
    always_ff @(posedge CLK25) begin
        if (enable == 1'b1) begin   // if enable = 0 stop address generation
            if (val < 320*240) begin    // if memory space is completely scanned
                val <= val + 1;
            end
        end
        
        if (vsync == 1'b0) begin
            val <= 17'b0;
        end
    end

endmodule

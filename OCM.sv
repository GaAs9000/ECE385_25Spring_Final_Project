module OCM #(
    parameter ADDR_WIDTH = 16,  // Address width parameter
    parameter DATA_WIDTH = 8    // Data width parameter
)(
    input  logic [DATA_WIDTH-1:0] data,
    input  logic [ADDR_WIDTH-1:0] rdaddress,
    input  logic rdclock,
    input  logic [ADDR_WIDTH-1:0] wraddress,
    input  logic wrclock,
    input  logic wren,
    output logic [DATA_WIDTH-1:0] q
);

    // Dual-port RAM memory array
    logic [DATA_WIDTH-1:0] ram_memory [0:(1<<ADDR_WIDTH)-1];
    
    // Write port
    always_ff @(posedge wrclock) begin
        if (wren) begin
            ram_memory[wraddress] <= data;
        end
    end
    
    // Read port
    always_ff @(posedge rdclock) begin
        q <= ram_memory[rdaddress];
    end

endmodule

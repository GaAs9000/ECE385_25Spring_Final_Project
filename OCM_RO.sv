module OCM_RO #(
    parameter ADDR_WIDTH = 16,  // Address width parameter
    parameter DATA_WIDTH = 8,    // Data width parameter
    parameter INIT_FILE = ""
)(
    input  logic [ADDR_WIDTH-1:0] rdaddress,
    input  logic rdclock,
    output logic [DATA_WIDTH-1:0] q
);

    // Dual-port RAM memory array
    logic [DATA_WIDTH-1:0] ram_memory [0:(1<<ADDR_WIDTH)-1];

    initial begin
        if (INIT_FILE != "") begin
            $readmemb(INIT_FILE, ram_memory);
        end
    end
    
    // Read port
    always_ff @(posedge rdclock) begin
        q <= ram_memory[rdaddress];
    end

endmodule

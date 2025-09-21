//-------------------------------------------------------------------------
//      lab8.sv                                                          --
//      Christine Chen                                                   --
//      Fall 2014                                                        --
//                                                                       --
//      Modified by Po-Han Huang                                         --
//      10/06/2017                                                       --
//                                                                       --
//      Fall 2017 Distribution                                           --
//                                                                       --
//      For use with ECE 385 Lab 8                                       --
//      UIUC ECE Department                                              --
//-------------------------------------------------------------------------


module top_level(input               CLOCK_50,
            input        [3:0]  KEY,          //bit 0 is set up as Reset
            input        [17:0] SW,
            output logic [6:0]  HEX0, HEX1, HEX2, HEX4, HEX5,
            // VGA Interface 
            output logic [7:0]  VGA_R,        //VGA Red
                                VGA_G,        //VGA Green
                                VGA_B,        //VGA Blue
            output logic        VGA_CLK,      //VGA Clock
                                VGA_SYNC_N,   //VGA Sync signal
                                VGA_BLANK_N,  //VGA Blank signal
                                VGA_VS,       //VGA virtical sync signal
                                VGA_HS,       //VGA horizontal sync signal
            output logic [7:0]  LEDG,

            input  logic        ov7670_pclk,
            output logic        ov7670_xclk,
            input  logic        ov7670_vsync,
            input  logic        ov7670_href,
            input  logic [7:0]  ov7670_data,
            output logic        ov7670_sioc,
            inout  wire         ov7670_siod,
            output logic        ov7670_pwdn,
            output logic        ov7670_reset
                    );

    // parameter BIN_THRESHOLD = 8'h5f;
    logic [7:0] BIN_THRESHOLD;
    logic gray_mode, invert;
    assign BIN_THRESHOLD = SW[7:0];
    assign gray_mode = SW[17];
    assign invert = SW[16];
    assign rotate_camera = SW[15];

    assign LEDG[7:5] = {gray_mode, invert, rotate_camera};

    HexDriver hex_driver_threshold0(
        .In0(BIN_THRESHOLD[3:0]),
        .Out0(HEX4)
    );
    HexDriver hex_driver_threshold1(
        .In0(BIN_THRESHOLD[7:4]),
        .Out0(HEX5)
    );

    logic Reset_h;

    assign Reset_h = ~KEY[0];

    // VGA Clock
    vga_clk vga_clk_inst(
        .inclk0(CLOCK_50),
        .c0(VGA_CLK)
    );

    // VGA Control
    logic [9:0] DrawX, DrawY;
    logic camera_area;
    logic detect_area;
    logic result_area;
    VGA_controller vga_control_inst(
        .Clk(CLOCK_50),
        .Reset(Reset_h),
        .VGA_CLK(VGA_CLK),
        .VGA_HS(VGA_HS),
        .VGA_VS(VGA_VS),
        .VGA_BLANK_N(VGA_BLANK_N),
        .VGA_SYNC_N(VGA_SYNC_N),
        .DrawX(DrawX),
        .DrawY(DrawY),
        .camera_area(camera_area),
        .detect_area(detect_area),
        .result_area(result_area)
    );

    // Color Mapper
    Color_Mapper color_mapper_inst(
        .read_data_gray(read_data_gray),
        .read_data_rgb(read_data_rgb),
        .gray_mode(gray_mode), // 1'b0 for RGB, 1'b1 for gray
        .DrawX(DrawX),
        .DrawY(DrawY),
        .invert(invert),
        .camera_area(camera_area),
        .detect_area(detect_area),
        .result_area(result_area),
        .result(inference_stored),
        .red(VGA_R),
        .green(VGA_G),
        .blue(VGA_B),
        .threashold(BIN_THRESHOLD)
    );

    // ov7670 camera
    logic config_finished;
    logic [16:0] wraddress;
    logic [11:0] pixel_captured;
    logic wren_captured;
    ov7670_controller ov7670_controller_inst(
        .clk(CLOCK_50),
        .resend(1'b0),
        .config_finished(config_finished),
        .sioc(ov7670_sioc),
        .siod(ov7670_siod),
        .reset(ov7670_reset),
        .pwdn(ov7670_pwdn),
        .xclk(ov7670_xclk),
    );
    ov7670_capture ov7670_capture_inst(
        .pclk(ov7670_pclk),
        .vsync(ov7670_vsync),
        .href(ov7670_href),
        .d(ov7670_data),
        .addr(wraddress),
        .dout(pixel_captured),
        .we(wren_captured)
    );
    logic [7:0] pixel_captured_gray;

    // Address Generator
    Address_Generator address_gen_inst(
        .CLK25(VGA_CLK),
        .enable(camera_area),
        .vsync(VGA_VS),
        .address(rdaddress)
    );

    logic [16:0] rdaddress;
    logic [11:0] read_data_rgb;
    logic [7:0] read_data_gray;
    logic [17:0] buffer_wr_address;
    assign buffer_wr_address = rotate_camera ? 17'd76799 + ~wraddress + 1 : wraddress;
    OCM #(17, 12) camera_buffer_inst(
        .wraddress(buffer_wr_address),
        .wrclock(ov7670_pclk),
        .data(pixel_captured),
        .wren(wren_captured),
        .rdaddress(rdaddress),
        .rdclock(VGA_CLK),
        .q(read_data_rgb)
    );
    Rgb2Gray rgb2gray_inst(
        .rgb(read_data_rgb),
        .gray(read_data_gray)
    );

    logic preprocess_done;
    logic hold_preprocessed;
    logic signed [31:0] preprocessed_data;
    logic [9:0] preprocessed_data_addr;
    logic preprocessed_data_wren;
    logic [2:0] preprocess_state;
    Preprocess_Controller preprocess_controller_inst(
        .clk25(VGA_CLK),
        .reset(Reset_h),
        .read_data_gray(read_data_gray),
        .threshold(BIN_THRESHOLD),
        .invert(invert),
        .detectArea(detect_area),
        .hold(hold_preprocessed),
        .preprocessed_data(preprocessed_data),
        .preprocessed_data_addr(preprocessed_data_addr),
        .preprocessed_data_wren(preprocessed_data_wren),
        .done(preprocess_done),
        .state(preprocess_state)
    );

    OCM #(10, 32) preprocessed_data_buffer_inst(
        .wraddress(preprocessed_data_addr),
        .wrclock(VGA_CLK),
        .data(preprocessed_data),
        .wren(preprocessed_data_wren),
        .rdaddress(sample_data_addr),
        .rdclock(CLOCK_50),
        .q(sample_data)
    );


    logic net_start, net_done;
    logic [3:0] inference, inference_stored; // 4-bit output for inference result
    logic [9:0] sample_data_addr;
    logic [31:0] sample_data;
    ANN ann_inst(
        .clk(CLOCK_50),
        .reset(Reset_h),
        .start(net_start),
        .sample_data_addr(sample_data_addr),
        .sample_data(sample_data),
        .done(net_done),
        .inference(inference)
    );

    always_ff @(posedge CLOCK_50 or posedge Reset_h) begin
        if (Reset_h) begin
            inference_stored <= 4'b0;
        end else if (net_done) begin
            inference_stored <= inference; // Store the inference result when done
        end
    end

    // Display Inference Result on HEX
    HexDriver hex_driver_main_fsm_state(
        .In0(inference_stored),
        .Out0(HEX0)
    );


    // Main FSM
    logic [3:0] main_fsm_state;
    Main_FSM main_fsm_inst(
        .clk(CLOCK_50),
        .reset(Reset_h),
        .KEY(KEY),
        .VGA_VS(VGA_VS),
        .config_finished(config_finished),
        .preprocess_done(preprocess_done),
        .hold_preprocessed(hold_preprocessed),
        .net_start(net_start),
        .net_done(net_done),
        .state(main_fsm_state)
    );


endmodule

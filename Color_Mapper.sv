module Color_Mapper (
	input logic [7:0] read_data_gray,
	input logic [11:0] read_data_rgb,
	input logic gray_mode,
	input logic [9:0] DrawX,
	input logic [9:0] DrawY,
	input logic invert,
	input logic camera_area,
	input logic detect_area,
	input logic result_area,
	input logic [3:0] result,
	input logic [7:0] threashold,

	output logic [7:0] red,
	output logic [7:0] green,
	output logic [7:0] blue
);

	logic [7:0] inverted;
	logic [4:0] result_char_row;
	logic [3:0] result_char_col;
	logic [7:0] result_char_data;

	font_rom font_rom_inst (
		.addr({result, result_char_row[4:1]}),
		.data(result_char_data)
	);

	always_comb
	begin
		red = 8'b0;
		green = 8'b0;
		blue = 8'b0;
		inverted = 8'b0;
		result_char_row = 4'b0;
		result_char_col = 3'b0;
		if (camera_area) begin
			if (gray_mode) begin
				// If in gray mode, use the gray data
				red = read_data_gray;
				green = read_data_gray;
				blue = read_data_gray;
			end else begin
				red = {read_data_rgb[11:8], read_data_rgb[11:8]};
				green = {read_data_rgb[7:4], read_data_rgb[7:4]};
				blue = {read_data_rgb[3:0], read_data_rgb[3:0]};
			end
			// green box
			if (DrawX >= 140 && DrawX < 180 && DrawY >= 100 && DrawY < 140) begin
				red = 8'b0;
				green = 8'b11111111;
				blue = 8'b0;
			end
			// inside the green box
			if (detect_area) begin
				inverted = (invert ^ (read_data_gray > threashold)) ? 8'hFF : 8'h00;
				red = inverted;
				green = inverted;
				blue = inverted;
			end
		end else if (result_area) begin
			result_char_row = DrawY - 104;
			result_char_col = DrawX - 360;
			if (result_char_data[7 - result_char_col[3:1]]) begin
				red = 8'hFF;
				green = 8'hFF;
				blue = 8'hFF;
			end else begin
				red = 8'h00;
				green = 8'h00;
				blue = 8'h00;
			end
		end
	end

endmodule

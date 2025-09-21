# FPGA Handwriting Number Recognition

We implemented a handwriting number recognition system entirely in hardware on FPGA. The system captures frames from a camera, preprocesses the data, performs inference using a Multi-Layer Perceptron (MLP), and displays the results on a VGA screen and a 7-segment display.

## Demonstration

https://github.com/user-attachments/assets/7e542d7e-9501-41cb-8e80-c75bd6b452bf

## Work Flow

1. **Data Capture and Display**: The frames are captured by the camera ov7670 and stored in the on-chip memory. The VGA Controller and Color Mapper will work together to display the frames on the up-left corner of the screen.
2. **Data Preprocessing**: The 32x32 area at the very center of the screen is binarized and then stored into another on-chip memory.
3. **Inference**: The binarized data is sent to the MLP with 1 hidden layer of 32 neurons.
4. **Result Display**: The result of the inference is displayed both on the screen and on the 7-segment display.

## Neural Network

The neural network is a Multi-Layer Perceptron (MLP) with the following structure:
- Input Layer: 1024 neurons (32x32 pixels)
- Hidden Layer: 32 neurons with ReLU activation
- Output Layer: 10 neurons (one for each digit 0-9)

We trained the MLP using Pytorch and then convert the best checkpoint to Q7.24 fixed-point format for hardware implementation. The weights and biases are loaded into the Read-Only On-Chip Memory (`OCM_RO`) for inference.

## User Interface

- The threshold value for binarization can be set using `SW[7:0]`.
- Whether to rotate the frame by 180 degrees can be set using `SW[15]`.
- Whether to invert the part used to infer can be set using `SW[16]`.
- Whether to display in grayscale or RGB mode can be set using `SW[17]`.

- The inference result is displayed both on the 7-segment display (`HEX0`) and on the VGA screen.

## DEBUG

- The state of the `Main_FSM` is displayed on `HEX1`.
- The state of the `Preprocess_Controller` is displayed on `HEX2`.

## Project Structure

```
.
├── ov7670/                  # ov7670 camera driver
├── ANN/                     # MLP network
├── Counter.sv               # Synchronous counter with asynchronous reset
├── VGA_controller.sv
├── Color_Mapper.sv
├── font_rom.sv
├── address_Generator.sv     # Generate the address of buffer frame for display
├── vga_clk.v                # Generate 25 MHz clock for VGA
├── OCM.sv                   # 2 ports on-chip memory
├── OCM_RO.sv                # Read-only on-chip memory for storing the MLP weights
├── rgb2gray.sv              # Convert RGB data to grayscale
├── Preprocess_Controller.sv # Controller to binarize and store the 32x32 area to on-chip memory
├── Main_FSM.sv              # Main finite state machine to control the whole system
├── top_level.sv             # Top-level module to instantiate all components
├── HexDriver.sv             # Convert Hexadecimal to 7-segment display

```

### Plagiarism

This project is only for research use. Any form of plagiarism is forbidden. I have modified the code so that it can't work correctly without any modification.

## Credit

- The ov7670 driver (`ov7670/`) is from [this project](https://www.dejazzer.com/eigenpi/digital_camera/digital_camera.html).

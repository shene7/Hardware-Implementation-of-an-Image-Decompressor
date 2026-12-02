# FPGA Image Decompressor

This project implements an image decompressor in SystemVerilog for a Cyclone IV E FPGA. It takes a compressed `.mic20` image, reconstructs the pixel data in hardware, and displays the result over VGA. We developed it as a team project for McMaster University's COMPENG 3DQ5 Digital Systems Design course.

The design processes 224 x 168 images using a 50 MHz system clock. Compressed data enters through UART and is stored in external SRAM. The decompression stages share access to that memory, while on-chip dual-port RAM holds transform coefficients and intermediate results.

## How it works

The implementation is split into three milestones. Data moves through them in the order M3, M2, then M1:

1. **Lossless decoding and inverse quantization (M3):** Reads the compressed bitstream, decodes coefficient values and zero runs, restores their positions within each block, and applies inverse quantization. The reconstructed coefficients are written directly into the RAM used by M2.
2. **Inverse transform (M2):** Applies a two-dimensional inverse discrete cosine transform to recover the Y, U, and V image components. It uses 8 x 16 blocks for luminance and 8 x 8 blocks for chrominance, with separate passes and intermediate storage for the matrix calculations.
3. **Chroma upsampling and colour conversion (M1):** Reconstructs the missing horizontal chroma samples, converts YUV values to RGB, and writes the packed pixel data back to SRAM for VGA output.

The top-level controller manages UART reception, starts the decompression stages, and enables VGA output once processing is complete. M3 is instantiated inside M2, which coordinates coefficient decoding with the inverse transform.

## Implementation

Most of the work is in coordinating the arithmetic with memory access. SRAM and block RAM reads have latency, so the state machines track when data becomes available and when each result can be written. The datapaths reuse multipliers across calculations and use fixed-point arithmetic, including scaling and clipping before storing pixel values.

The project also includes a Python reference model and SystemVerilog testbenches. The reference model generates decoded images and intermediate data for comparison. The testbenches emulate SRAM, check the hardware output against reference data, and write an output image for inspection.

## Repository layout

| Folder | Contents |
| --- | --- |
| `rtl/` | Decompression modules, top-level controller, memory and board interfaces |
| `tb/` | SystemVerilog testbenches and SRAM emulator |
| `sim/` | ModelSim compilation, simulation, and waveform scripts |
| `sw/` | Python encoder, decoder, and image comparison model |
| `data/` | Example images, compressed inputs, and reference outputs |
| `syn/` | Quartus project and saved build reports |
| `board/` | FPGA pin assignments and timing constraints |
| `doc/` | Project specification and team report |

## Running the project

### Software model

The reference model requires Python, NumPy, and Pillow. From `sw/`:

```sh
python -m pip install numpy pillow
python main.py -decode ../data/example_2026_0.mic20
```

The same script supports `-encode input.ppm [0|1]` and `-compare original.ppm decoded.ppm`.

### Hardware simulation

Use ModelSim or Questa with the Intel FPGA simulation libraries available. From the simulator's console, change to `sim/` and run:

```tcl
do run.do
```

The current compilation script selects `tb_project_v0.sv`. Input and reference file paths are defined in the testbench. Keep only one testbench defining the `TB` module enabled at a time.

### FPGA build

Open `syn/project.qpf` in Quartus. The project targets the Cyclone IV E `EP4CE115F29C7` device and includes the board pin assignments and timing constraints.

The RAM initialization files (`C8.mif`, `C16.mif`, and `RAM_init.mif`) are included in `rtl/`. Saved synthesis reports are included in `syn/`.

## Credits

This repository includes course-provided interface modules, testbench scaffolding, and the Python reference model alongside our project implementation. The original copyright notices are retained in those files. The team report is available in `doc/fangm16_shene7_3dq5_report.pdf`.

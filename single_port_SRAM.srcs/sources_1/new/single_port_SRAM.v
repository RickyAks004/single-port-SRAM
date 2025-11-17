`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 16.11.2025 15:36:37
// Design Name: 
// Module Name: single_port_SRAM
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: Single-port synchronous SRAM: 1-cycle read latency,
//              write on posedge when we_n==0.
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Revision 0.02 - Fix write behavior and comments
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module single_port_SRAM #(
  parameter ADDR_WIDTH = 6,
  parameter DATA_WIDTH = 32
)(
  input  wire                    clk,
  input  wire                    rst_n,
  input  wire                    we_n,       // active low write enable: 0 = write, 1 = read
  input  wire [ADDR_WIDTH-1:0]   addr,
  input  wire [DATA_WIDTH-1:0]   din,
  output reg  [DATA_WIDTH-1:0]   dout
);

  localparam DEPTH = (1 << ADDR_WIDTH);

  // memory array
  reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

  // Registered address to model 1-cycle synchronous read
  reg [ADDR_WIDTH-1:0] addr_r;
  // reg                  we_r;                  // *** REMOVED *** not needed
  // reg [DATA_WIDTH-1:0] din_r;                // *** REMOVED *** not needed

  integer i;
  initial begin
    // initialize memory to zero for simulation determinism
    for (i = 0; i < DEPTH; i = i+1) mem[i] = {DATA_WIDTH{1'b0}};
    dout   = {DATA_WIDTH{1'b0}};
    addr_r = {ADDR_WIDTH{1'b0}};
    // we_r   = 1'b1;                           // *** REMOVED ***
    // din_r  = {DATA_WIDTH{1'b0}};             // *** REMOVED ***
  end

  // synchronous behavior: 1-cycle read latency, write on current address
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      addr_r <= {ADDR_WIDTH{1'b0}};
      dout   <= {DATA_WIDTH{1'b0}};
      // we_r   <= 1'b1;                        // *** REMOVED ***
      // din_r  <= {DATA_WIDTH{1'b0}};          // *** REMOVED ***
    end else begin
      // capture address for next-cycle read
      addr_r <= addr;

      // Perform write with current address/data when we_n is low
      if (we_n == 1'b0) begin                  // *** CHANGED: use current we_n ***
        mem[addr] <= din;                      // *** CHANGED: write to mem[addr] ***
      end

      // Read behavior: dout shows mem at previous cycle's address (addr_r)
      dout <= mem[addr_r];                     // 1-cycle latency read
    end
  end

  // optional: simple extra task for direct access in testbench (non-synth)
  `ifndef SYNTHESIS
  task force_write;
    input [ADDR_WIDTH-1:0] a;
    input [DATA_WIDTH-1:0] d;
    begin
      mem[a] = d;
    end
  endtask
  `endif
  
endmodule

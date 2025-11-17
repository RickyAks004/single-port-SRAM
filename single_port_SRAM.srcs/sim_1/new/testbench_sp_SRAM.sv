`timescale 1ns/1ps

module tb_single_port_SRAM;                    // *** CHANGED: new TB name ***

  // parameters -- match DUT
  parameter ADDR_WIDTH = 6;
  parameter DATA_WIDTH = 32;
  parameter DEPTH      = (1 << ADDR_WIDTH);

  reg                     clk;
  reg                     rst_n;
  reg                     we_n;
  reg  [ADDR_WIDTH-1:0]   addr;
  reg  [DATA_WIDTH-1:0]   din;
  wire [DATA_WIDTH-1:0]   dout;

  // DUT instantiation
  single_port_SRAM #(
    .ADDR_WIDTH(ADDR_WIDTH),
    .DATA_WIDTH(DATA_WIDTH)
  ) dut (
    .clk  (clk),
    .rst_n(rst_n),
    .we_n (we_n),
    .addr (addr),
    .din  (din),
    .dout (dout)
  );

  // --- simulation bookkeeping
  integer i;
  integer errors;
  initial begin
    errors = 0;
  end

  // Clock
  initial begin
    clk = 0;
    forever #5 clk = ~clk; // 100MHz clock => period = 10ns
  end

  // Dump for GTKWave (if using iverilog/gtkwave). Vivado will create its own waveform.
  initial begin
`ifdef VCD
    $dumpfile("tb_single_port_SRAM.vcd");
    $dumpvars(0, tb_single_port_SRAM);
`endif
  end

  // Reset sequence
  initial begin
    rst_n = 0;
    we_n  = 1;
    addr  = '0;
    din   = '0;
    #25; // two-and-a-half clock cycles
    rst_n = 1;

    // *** FIXED: initialize we_n_prev to avoid SVA false alarm on first posedge
    // set we_n_prev to the current we_n value so the property comparison has known values
    we_n_prev = we_n; // *** FIXED ***

    // give a couple of clocks after reset
    repeat (2) @(posedge clk);
    // start tests
    deterministic_test();
    randomized_test(500);
    summary_and_finish();
  end

  // deterministic test: write then read back (1-cycle latency SRAM)
  task deterministic_test();
    begin
      $display("[%0t] --- Deterministic test start", $time);

      // Write pattern: data = addr * 3 + 7
      for (i = 0; i < DEPTH; i = i + 1) begin
        @(negedge clk);
        we_n = 1'b0;
        addr = i[ADDR_WIDTH-1:0];
        din  = i*3 + 7;
        @(posedge clk);
        @(posedge clk);
      end

      // small gap
      repeat (2) @(posedge clk);

      // read back: 1-cycle read latency
      for (i = 0; i < DEPTH; i = i + 1) begin
        @(negedge clk);
        we_n = 1'b1;
        addr = i[ADDR_WIDTH-1:0];
        @(posedge clk);
        @(posedge clk);
        if (dout !== (i*3 + 7)) begin
          $display("[%0t] ERROR: addr=%0d expected=%0h got=%0h",
                    $time, i, (i*3 +7), dout);
          errors = errors + 1;
        end
      end
      $display("[%0t] --- Deterministic test done", $time);
    end
  endtask

  // randomized stress test
  task randomized_test (input integer ncycles);
    integer   k;
    reg [DATA_WIDTH-1:0] golden [0:DEPTH-1];
    reg [ADDR_WIDTH-1:0] addr_q;
    reg                   is_read_q;
    reg [ADDR_WIDTH-1:0] addr_next;
    reg                   is_read_next;
    begin
      // init golden memory from previous deterministic test values
      for (k = 0; k < DEPTH; k = k+1)
        golden[k] = k*3 + 7;

      addr_q     = '0;
      is_read_q  = 1'b0;
      addr_next  = '0;
      is_read_next = 1'b0;

      $display("[%0t] --- Randomized test (%0d ops) start", $time, ncycles);

      for (k = 0; k < ncycles; k = k+1) begin
        // drive next cycle's operation at negedge
        @(negedge clk);
        if ($urandom_range(0,9) < 3) begin
          // write (30%)
          we_n     = 1'b0;
          addr_next = $urandom_range(0, DEPTH-1);
          din      = $urandom();
          addr     = addr_next;
          is_read_next = 1'b0;
          golden[addr_next] = din;
        end else begin
          // read (70%)
          we_n     = 1'b1;
          addr_next = $urandom_range(0, DEPTH-1);
          addr     = addr_next;
          is_read_next = 1'b1;
        end

        // on this posedge, DUT captures addr into addr_r and may write
        @(posedge clk);

        // pipeline the info for the *next* cycle's read check
        addr_q    <= addr_next;
        is_read_q <= is_read_next;

        // one more posedge where dout should correspond to previous addr_q
        @(posedge clk);

        if (is_read_q) begin
          if (dout !== golden[addr_q]) begin
            $display("[%0t] ERROR (rand): addr=%0d expected=%0h got=%0h",
                      $time, addr_q, golden[addr_q], dout);
            errors = errors + 1;
          end
        end
      end
      $display("[%0t] --- Randomized test done", $time);
    end
  endtask

  // Simple check: we_n must not change exactly at posedge clk
  // (it may change on negedge due to TB stimulus)
  reg we_n_prev;                               // *** NEW ***
  always @(posedge clk) begin
    we_n_prev <= we_n;
  end

  property we_not_change_at_posedge;           // *** NEW property ***
    @(posedge clk) we_n == we_n_prev;
  endproperty

  assert property (we_not_change_at_posedge)
    else $error("[%0t] SVA_violation: we_n changed at posedge", $time);

  // summary
  task summary_and_finish();
    begin
      #100;
      if (errors == 0)
        $display("[%0t] TEST PASSED: no errors", $time);
      else
        $display("[%0t] TEST FAILED: %0d errors", $time, errors);
      $finish;
    end
  endtask

endmodule

`timescale 1ns/1ps
`default_nettype none

module tb_adder8;
  // Horloge / reset
  reg clk, rst_n;

  // DUT I/O
  reg  [7:0] in_byte;
  reg        in_valid;
  wire       in_ready;

  wire [7:0] out_byte;
  wire       out_valid;
  reg        out_ready;

  // DUT (connexions explicites)
  adder8 dut (
    .clk(clk), .rst_n(rst_n),
    .in_byte(in_byte), .in_valid(in_valid), .in_ready(in_ready),
    .out_byte(out_byte), .out_valid(out_valid), .out_ready(out_ready)
  );

  // Horloge 100 MHz
  initial clk = 1'b0;
  always #5 clk = ~clk;

  // Toujours prêt côté sortie (tu peux mettre un pattern si tu veux tester le back-pressure)
  initial out_ready = 1'b1;

  // ===== Scoreboard auto-aligné (FIFO circulaire) =====
  reg [7:0] exp_fifo [0:1023];
  integer wr_ptr, rd_ptr;

  task push_expected(input [7:0] x);
    begin
      exp_fifo[wr_ptr] = x + 8'd2;  // wrap 8 bits implicite
      wr_ptr = wr_ptr + 1;
    end
  endtask

  // Checker à la conso
  always @(posedge clk) begin
    if (rst_n && out_valid && out_ready) begin
      if (rd_ptr >= wr_ptr) begin
        $display("[%0t] ERROR: FIFO underflow (rd=%0d wr=%0d)", $time, rd_ptr, wr_ptr);
        $fatal(1);
      end
      if (out_byte !== exp_fifo[rd_ptr]) begin
        $display("[%0t] MISMATCH: got=%0d exp=%0d (idx=%0d)", $time, out_byte, exp_fifo[rd_ptr], rd_ptr);
        $fatal(1);
      end
      rd_ptr = rd_ptr + 1;
    end
  end

  // ===== Driver d'entrée =====
  task send_byte(input [7:0] v);
    begin
      @(posedge clk);
      while (!in_ready) @(posedge clk);

      in_byte  <= v;
      in_valid <= 1'b1;
      push_expected(v);      // au handshake
      @(posedge clk);
      in_valid <= 1'b0;
    end
  endtask

  // Stimuli
  integer i;
  initial begin
    in_byte=0; in_valid=0; wr_ptr=0; rd_ptr=0;
    rst_n=0; repeat (4) @(posedge clk); rst_n=1;

    // 0..255
    for (i=0; i<256; i=i+1) send_byte(i[7:0]);

    // Attendre vidange complète
    wait (rd_ptr == wr_ptr);
    repeat (4) @(posedge clk);

    $display("OK !");
    $finish;
  end
endmodule

`default_nettype wire

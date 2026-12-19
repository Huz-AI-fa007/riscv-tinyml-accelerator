`timescale 1ns / 1ps
// Runs the official riscv-tests (rv32ui + rv32um, github.com/riscv-software-src/riscv-tests) on YOUR core,
// one after another in ONE simulation, and prints a pass/fail table.
//
// Each test = two files made from the official .S source with a bare startup file (no CSRs):
//   <name>.text.mem  -> instruction memory (1024 words, from address 0)
//   <name>.data.mem  -> data memory at byte 0x2000 (the file starts with @800 = word 0x800)
// A test ends with ONE store to address 0x7F0 ("tohost"):
//   value 1                 = PASS
//   value (n << 1) | 1      = FAIL in test case n (look for "TEST_..( n, ..." in the .S file)
//
// Top = tb_riscv_tests. Needs: your riscvpipe + everything under it, your imem.sv and dmem.sv (block-RAM versions).
// The testbench loads new contents into your memories by HIERARCHICAL path: im.RAM and dm.RAM.
// If your memory array is not called RAM, change the two $readmemh lines.
// In Vivado: set DIR below, then "run all". Takes about 1.5 ms of simulated time.
module tb_riscv_tests();
  localparam string DIR = "C:/Users/huzai/Riscv_pipeline/riscv-tests/mem/";   // folder with the .mem files, forward slashes!
  localparam int    NT  = 51;
  localparam int    MAXCYC = 20000;                                       // per test (longest needs ~2000)

  string names [NT];
  initial begin
    names[0] = "rv32ui-add";
    names[1] = "rv32ui-addi";
    names[2] = "rv32ui-and";
    names[3] = "rv32ui-andi";
    names[4] = "rv32ui-auipc";
    names[5] = "rv32ui-beq";
    names[6] = "rv32ui-bge";
    names[7] = "rv32ui-bgeu";
    names[8] = "rv32ui-blt";
    names[9] = "rv32ui-bltu";
    names[10] = "rv32ui-bne";
    names[11] = "rv32ui-fence";
    names[12] = "rv32ui-fence_i";
    names[13] = "rv32ui-jal";
    names[14] = "rv32ui-jalr";
    names[15] = "rv32ui-lb";
    names[16] = "rv32ui-lbu";
    names[17] = "rv32ui-ld_st";
    names[18] = "rv32ui-lh";
    names[19] = "rv32ui-lhu";
    names[20] = "rv32ui-lui";
    names[21] = "rv32ui-lw";
    names[22] = "rv32ui-ma_data";
    names[23] = "rv32ui-or";
    names[24] = "rv32ui-ori";
    names[25] = "rv32ui-sb";
    names[26] = "rv32ui-sh";
    names[27] = "rv32ui-simple";
    names[28] = "rv32ui-sll";
    names[29] = "rv32ui-slli";
    names[30] = "rv32ui-slt";
    names[31] = "rv32ui-slti";
    names[32] = "rv32ui-sltiu";
    names[33] = "rv32ui-sltu";
    names[34] = "rv32ui-sra";
    names[35] = "rv32ui-srai";
    names[36] = "rv32ui-srl";
    names[37] = "rv32ui-srli";
    names[38] = "rv32ui-st_ld";
    names[39] = "rv32ui-sub";
    names[40] = "rv32ui-sw";
    names[41] = "rv32ui-xor";
    names[42] = "rv32ui-xori";
    names[43] = "rv32um-div";
    names[44] = "rv32um-divu";
    names[45] = "rv32um-mul";
    names[46] = "rv32um-mulh";
    names[47] = "rv32um-mulhsu";
    names[48] = "rv32um-mulhu";
    names[49] = "rv32um-rem";
    names[50] = "rv32um-remu";
  end

  logic        clk = 0, reset = 1;
  logic [31:0] PCF, InstrF, ReadDataM, StoreDataM, WriteData, DataAdr;
  logic [3:0]  ByteEnM;
  logic        MemWrite;

  // same wiring as top_bram.sv: core + your block-RAM imem / dmem
  riscvpipe rv(clk, reset, PCF, InstrF, MemWrite, DataAdr, WriteData, StoreDataM, ByteEnM, ReadDataM);
  imem      im(clk, PCF, InstrF);
  dmem      dm(clk, MemWrite, ByteEnM, DataAdr, StoreDataM, ReadDataM);

  always #20 clk = ~clk;                                                  // 25 MHz, like on the board

  // catch the tohost store
  logic        done = 0;
  logic [31:0] result;
  always @(negedge clk)
    if (!reset && MemWrite && DataAdr === 32'h7F0) begin done <= 1; result <= WriteData; end

  int    npass = 0, nfail = 0, cyc;
  string verdict;

  initial begin
    $display("");
    $display("  #  test                 result     cycles");
    $display("  -- -------------------- ---------- ------");
    #1;                                                                   // let the names[] block run first
    for (int i = 0; i < NT; i++) begin
      reset = 1;
      @(posedge clk); #1;
      $readmemh({DIR, names[i], ".text.mem"}, im.RAM);
      $readmemh({DIR, names[i], ".data.mem"}, dm.RAM);
      done = 0;
      repeat (3) @(posedge clk);
      #1 reset = 0;
      cyc = 0;
      while (!done && cyc < MAXCYC) begin @(posedge clk); cyc++; end
      if (!done)                 begin verdict = "TIMEOUT";                                 nfail++; end
      else if (result === 32'd1) begin verdict = "pass";                                    npass++; end
      else                       begin verdict = $sformatf("FAIL #%0d", result >> 1);       nfail++; end
      if (names[i] == "rv32ui-fence_i" && verdict != "pass") verdict = {verdict, "   (expected: needs self-modifying code (instruction memory is separate and read-only))"};
      if (names[i] == "rv32ui-ma_data" && verdict != "pass") verdict = {verdict, "   (expected: misaligned loads/stores (core has no trap / misaligned support))"};
      $display("  %2d %-20s %-10s %6d", i + 1, names[i], verdict, cyc);
    end
    $display("");
    $display("riscv-tests: %0d / %0d passed, %0d failed", npass, NT, nfail);
    $finish;
  end
endmodule

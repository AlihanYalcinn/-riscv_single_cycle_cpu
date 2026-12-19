module tb_riscv;
    logic        clk;
    logic        rst;
    logic [31:0] pc;
    logic [31:0] instruction;
    logic [31:0] alu_result;
    logic [31:0] write_data;
    logic [31:0] read_data;
    logic [31:0] result;

    riscv_single_cycle dut (
        .clk         (clk),
        .rst         (rst),
        .pc          (pc),
        .instruction (instruction),
        .alu_result  (alu_result),
        .write_data  (write_data),
        .read_data   (read_data),
        .result      (result)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_riscv);

        rst = 1'b1;
        #10;
        rst = 1'b0;

        #100;
        $finish;
    end
endmodule
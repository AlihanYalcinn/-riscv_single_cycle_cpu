module program_counter (
    input  logic        clk,
    input  logic        rst,
    input  logic        pc_src,
    input  logic [31:0] imm_ext,
    output logic [31:0] pc
);
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            pc <= 32'd0;
        end else if (pc_src) begin
            pc <= pc + imm_ext;
        end else begin
            pc <= pc + 32'd4;
        end
    end
endmodule


module instruction_memory (
    input  logic [31:0] addr,
    output logic [31:0] instruction
);
    logic [31:0] rom [0:255];

    initial begin
        $readmemh("program.mem", rom);
    end

    assign instruction = rom[addr[9:2]];
endmodule


module register_file (
    input  logic        clk,
    input  logic        rst,
    input  logic        reg_write,
    input  logic [4:0]  a1,
    input  logic [4:0]  a2,
    input  logic [4:0]  a3,
    input  logic [31:0] wd3,
    output logic [31:0] rd1,
    output logic [31:0] rd2
);
    logic [31:0] regs [0:31];
    integer i;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            for (i = 0; i < 32; i = i + 1) begin
                regs[i] <= 32'd0;
            end
        end else if (reg_write && (a3 != 5'd0)) begin
            regs[a3] <= wd3;
        end
    end

    assign rd1 = (a1 == 5'd0) ? 32'd0 : regs[a1];
    assign rd2 = (a2 == 5'd0) ? 32'd0 : regs[a2];
endmodule


module imm_gen (
    input  logic [31:0] instr,
    output logic [31:0] imm_ext
);
    always_comb begin
        case (instr[6:0])
            7'b0010011, 7'b0000011: begin
                imm_ext = {{20{instr[31]}}, instr[31:20]};
            end
            7'b0100011: begin
                imm_ext = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            end
            7'b1100011: begin
                imm_ext = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            end
            default: begin
                imm_ext = 32'd0;
            end
        endcase
    end
endmodule



module control_unit (
    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic       funct7_5,
    output logic       reg_write,
    output logic       alu_src,
    output logic       mem_read,
    output logic       mem_write,
    output logic       result_src,
    output logic       branch,
    output logic [2:0] alu_control
);
    always_comb begin
        reg_write   = 1'b0;
        alu_src     = 1'b0;
        mem_read    = 1'b0;
        mem_write   = 1'b0;
        result_src  = 1'b0;
        branch      = 1'b0;
        alu_control = 3'b000;

        case (opcode)
            7'b0110011: begin
                reg_write = 1'b1;
                case (funct3)
                    3'b000: alu_control = funct7_5 ? 3'b001 : 3'b000;
                    3'b111: alu_control = 3'b010;
                    3'b110: alu_control = 3'b011;
                    default: alu_control = 3'b000;
                endcase
            end
            7'b0010011: begin
                reg_write   = 1'b1;
                alu_src     = 1'b1;
                alu_control = 3'b000;
            end
            7'b0000011: begin
                reg_write   = 1'b1;
                alu_src     = 1'b1;
                mem_read    = 1'b1;
                result_src  = 1'b1;
                alu_control = 3'b000;
            end
            7'b0100011: begin
                alu_src     = 1'b1;
                mem_write   = 1'b1;
                alu_control = 3'b000;
            end
            7'b1100011: begin
                branch      = 1'b1;
                alu_control = 3'b001;
            end
            default: begin
                reg_write   = 1'b0;
                alu_src     = 1'b0;
                mem_read    = 1'b0;
                mem_write   = 1'b0;
                result_src  = 1'b0;
                branch      = 1'b0;
                alu_control = 3'b000;
            end
        endcase
    end
endmodule




module alu_32bit (
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  logic [2:0]  alu_control,
    output logic [31:0] result,
    output logic        zero
);
    always_comb begin
        case (alu_control)
            3'b000:  result = a + b;
            3'b001:  result = a - b;
            3'b010:  result = a & b;
            3'b011:  result = a | b;
            default: result = 32'd0;
        endcase
    end

    assign zero = (result == 32'd0);
endmodule



module data_memory (
    input  logic        clk,
    input  logic        mem_read,
    input  logic        mem_write,
    input  logic [31:0] addr,
    input  logic [31:0] wd,
    output logic [31:0] rd
);
    logic [31:0] ram [0:255];

    always_ff @(posedge clk) begin
        if (mem_write) begin
            ram[addr[9:2]] <= wd;
        end
    end

    assign rd = mem_read ? ram[addr[9:2]] : 32'd0;
endmodule

module riscv_single_cycle (
    input  logic        clk,
    input  logic        rst,
    output logic [31:0] pc,
    output logic [31:0] instruction,
    output logic [31:0] alu_result,
    output logic [31:0] write_data,
    output logic [31:0] read_data,
    output logic [31:0] result
);
    logic [31:0] rd1, rd2, imm_ext, src_b;
    logic        reg_write, alu_src, mem_read, mem_write, result_src, branch;
    logic [2:0]  alu_control;
    logic        zero, pc_src;

    assign pc_src     = branch & zero;
    assign src_b      = alu_src ? imm_ext : rd2;
    assign write_data = rd2;
    assign result     = result_src ? read_data : alu_result;

    program_counter u_pc (
        .clk     (clk),
        .rst     (rst),
        .pc_src  (pc_src),
        .imm_ext (imm_ext),
        .pc      (pc)
    );

    instruction_memory u_im (
        .addr        (pc),
        .instruction (instruction)
    );

    control_unit u_cu (
        .opcode      (instruction[6:0]),
        .funct3      (instruction[14:12]),
        .funct7_5    (instruction[30]),
        .reg_write   (reg_write),
        .alu_src     (alu_src),
        .mem_read    (mem_read),
        .mem_write   (mem_write),
        .result_src  (result_src),
        .branch      (branch),
        .alu_control (alu_control)
    );

    register_file u_rf (
        .clk       (clk),
        .rst       (rst),
        .reg_write (reg_write),
        .a1        (instruction[19:15]),
        .a2        (instruction[24:20]),
        .a3        (instruction[11:7]),
        .wd3       (result),
        .rd1       (rd1),
        .rd2       (rd2)
    );

    imm_gen u_ig (
        .instr   (instruction),
        .imm_ext (imm_ext)
    );

    alu_32bit u_alu (
        .a           (rd1),
        .b           (src_b),
        .alu_control (alu_control),
        .result      (alu_result),
        .zero        (zero)
    );

    data_memory u_dm (
        .clk       (clk),
        .mem_read  (mem_read),
        .mem_write (mem_write),
        .addr      (alu_result),
        .wd        (rd2),
        .rd        (read_data)
    );
endmodule
`timescale 1ns/1ps

module testbench;

// DUT parameters
parameter T_DATA_WIDTH = 4;
parameter S_DATA_COUNT = 2;
parameter M_DATA_COUNT = 2;

localparam T_ID___WIDTH = $clog2(S_DATA_COUNT);
localparam T_DEST_WIDTH = $clog2(M_DATA_COUNT);


// Module inputs/outputs
logic clk;
logic rst_n;

logic [T_DATA_WIDTH-1:0] m_data_o [S_DATA_COUNT-1:0];
logic [T_DEST_WIDTH-1:0] m_dest_o [S_DATA_COUNT-1:0];
logic [S_DATA_COUNT-1:0] m_last_o;
logic [S_DATA_COUNT-1:0] m_valid_o;
wire  [S_DATA_COUNT-1:0] m_ready_i;

wire  [T_DATA_WIDTH-1:0] s_data_i [M_DATA_COUNT-1:0];
wire  [T_ID___WIDTH-1:0] s_id_i [M_DATA_COUNT-1:0];
wire  [M_DATA_COUNT-1:0] s_last_i;
wire  [M_DATA_COUNT-1:0] s_valid_i;
logic [M_DATA_COUNT-1:0] s_ready_o;


// DUT for test
stream_xbar #(
    .T_DATA_WIDTH ( T_DATA_WIDTH ),
    .S_DATA_COUNT ( S_DATA_COUNT ),
    .M_DATA_COUNT ( M_DATA_COUNT )
) dut (
    .rst_n     ( rst_n     ),
    .clk       ( clk       ),
    .s_data_i  ( m_data_o  ),
    .s_dest_i  ( m_dest_o  ),
    .s_last_i  ( m_last_o  ),
    .s_valid_i ( m_valid_o ),
    .s_ready_o ( m_ready_i ),
    .m_data_o  ( s_data_i  ),
    .m_id_o    ( s_id_i    ),
    .m_last_o  ( s_last_i  ),
    .m_valid_o ( s_valid_i ),
    .m_ready_i ( s_ready_o )
);


// clocks and reset
localparam CLK_PERIOD = 10;

initial clk = 1'b0;

always #(CLK_PERIOD/2) clk = ~clk;

task automatic reset_dut();
    rst_n = 1'b0;

    m_valid_o = '0;
    m_last_o  = '0;
    s_ready_o = '1;

    for (int i = 0; i < S_DATA_COUNT; i++) begin
        m_data_o[i] = '0;
        m_dest_o[i] = '0;
    end

    repeat (2) @(negedge clk);

    rst_n = 1'b1;
endtask


// task: check outputs of the DUT with expected data
task automatic check_outputs(input int fd, input int vector_num, output int error);

    int ret;

    logic [M_DATA_COUNT*T_DATA_WIDTH-1:0] data;
    logic [M_DATA_COUNT*T_ID___WIDTH-1:0] id;
    logic [M_DATA_COUNT-1:0] last;
    logic [M_DATA_COUNT-1:0] valid;
    logic [S_DATA_COUNT-1:0] ready;

    error = 0;

    ret = $fscanf(fd, "%h %b %b %b %b", data, id, last, valid, ready);

    if (ret != 5)
        $fatal(1, "Invalid output vector %0d", vector_num);

    for (int i = 0; i < M_DATA_COUNT; i++) begin
        if (valid[i]) begin
            if (data[i*T_DATA_WIDTH +: T_DATA_WIDTH] !== s_data_i[i]) begin
                error++;
                $display("Slave %0d DATA is invalid. Expected: %0h Actual: %0h", i, data[i*T_DATA_WIDTH +: T_DATA_WIDTH], s_data_i[i]);
            end

            if (id[i*T_ID___WIDTH +: T_ID___WIDTH] !== s_id_i[i]) begin
                error++;
                $display("Slave %0d ID is invalid. Expected: %0h Actual: %0h", i, id[i*T_ID___WIDTH +: T_ID___WIDTH], s_id_i[i]);
            end

            if (last[i] !== s_last_i[i]) begin
                error++;
                $display("Slave %0d LAST is invalid. Expected: %0b Actual: %0b", i, last[i], s_last_i[i]);
            end
        end
    end

    if (valid !== s_valid_i) begin
        error++;
        $display("VALID is invalid. Expected: %0b Actual: %0b", valid, s_valid_i);
    end

    if (ready !== m_ready_i) begin
        error++;
        $display("READY is invalid. Expected: %0b Actual: %0b", ready, m_ready_i);
    end

    if (error != 0)
        $display("[%0t] Vector %0d: Output mismatch. Error num = %0d\n", $time, vector_num, error);

endtask


// task: put expected data to the inputs and check the outputs
task automatic run_test(input string in_filename, input string out_filename);

    int fd_in;
    int fd_out;
    int ret;
    int error;
    int total_errors;
    int vector_num;

    logic [S_DATA_COUNT*T_DATA_WIDTH-1:0] data;
    logic [S_DATA_COUNT*T_DEST_WIDTH-1:0] dest;
    logic [S_DATA_COUNT-1:0] last;
    logic [S_DATA_COUNT-1:0] valid;
    logic [M_DATA_COUNT-1:0] ready;

    fd_in  = $fopen(in_filename, "r");
    fd_out = $fopen(out_filename, "r");

    if (fd_in == 0 || fd_out == 0)
        $fatal(1, "Cannot open test vectors");

    total_errors = 0;
    vector_num = 0;

    @(posedge clk);

    ret = $fscanf(fd_in, "%h %b %b %b %b", data, dest, last, valid, ready);

    while (ret == 5) begin

        vector_num++;

        // MASTER INPUTS
        for (int i = 0; i < S_DATA_COUNT; i++) begin
            m_data_o[i] <= data[i*T_DATA_WIDTH +: T_DATA_WIDTH];
            m_dest_o[i] <= dest[i*T_DEST_WIDTH +: T_DEST_WIDTH];
        end

        m_last_o  <= last;
        m_valid_o <= valid;

        // SLAVE INPUTS
        s_ready_o <= ready;

        @(posedge clk);

        // CHECK MASTER AND SLAVE OUTPUTS
        check_outputs(fd_out, vector_num, error);

        total_errors += error;

        ret = $fscanf(fd_in, "%h %b %b %b %b", data, dest, last, valid, ready);
    end

    if (ret != -1 && !(ret == 0 && $feof(fd_in))) $fatal(1, "Invalid input vector %0d: fscanf returned %0d", vector_num + 1, ret);
        
    if (vector_num == 0)  $fatal(1, "Empty test vector file");

    @(posedge clk);
    m_valid_o <= '0;

    $fclose(fd_in);
    $fclose(fd_out);

    if (total_errors == 0)
        $display("TEST PASSED. Checked vectors: %0d\n", vector_num);
    else
        $display("TEST FAILED. Checked vectors: %0d. Total errors: %0d\n", vector_num, total_errors);

endtask


initial begin
    for (int i = 1; i <= 15; i++) begin
        reset_dut();

        $display("Running test_%02d", i);

        run_test(
            $sformatf("tb/check_vectors/test_%02d/inputs.txt", i),
            $sformatf("tb/check_vectors/test_%02d/outputs.txt", i)
        );
    end

    $finish;
end


initial begin
    $dumpfile("build/wave.vcd");
    $dumpvars(0, testbench);
end

endmodule
